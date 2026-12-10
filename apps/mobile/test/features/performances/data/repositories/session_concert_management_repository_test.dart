import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/performances/data/repositories/concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/session_concert_management_repository.dart';
import 'package:highfive/features/performances/data/services/concert_detail_service.dart';
import 'package:highfive/features/performances/data/services/concert_management_service.dart';

import '../../../../helpers/concert_http_adapter.dart';

const _path = '/api/v1/concerts/84';
const _remove = '$_path/teams/21';

void main() {
  late Dio dio;
  late SessionConcertManagementRepository session;
  late ConcertHttpAdapter http;
  late bool hasGuest;
  late bool deleted;
  late String status;
  late ResponseBody Function() onDelete;

  setUp(() {
    hasGuest = true;
    deleted = false;
    status = 'PREPARING';
    onDelete = () => concertResponse({});
    http = ConcertHttpAdapter((request) {
      if (request.method == 'DELETE') return onDelete();
      expect(request.method, 'GET');
      if (deleted) {
        return concertResponse(null, status: 404, code: 'CONCERT_001');
      }
      if (request.path == _path) {
        return concertResponse({
          ...concertData(status: status),
          'myPermissions': {'isHostLeader': true, 'isTeamLeader': true},
        });
      }
      expect(request.path, '$_path/lineup');
      return concertResponse({
        'teams': [
          for (final id in [9, if (hasGuest) 21])
            {
              'isHost': id == 9,
              'band': {
                'bandId': id,
                'name': '팀 $id',
                'profileImageUrl': null,
                'genres': [],
                'memberCount': 2,
              },
            },
        ],
        'emptySlotCount': hasGuest ? 0 : 1,
      });
    });
    dio = Dio(BaseOptions(baseUrl: 'https://fixture.invalid'))
      ..httpClientAdapter = http;
    final reads = ConcertDetailService(dio);
    session = SessionConcertManagementRepository(
      RemoteConcertRepository(reads),
      RemoteConcertParticipantsRepository(reads),
      ConcertManagementService(dio),
    );
  });

  tearDown(() {
    session.endSession();
    dio.close(force: true);
  });

  Matcher errorCode(String code) =>
      throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

  ({Future<void> received, void Function() release}) holdFirstGet(String path) {
    final received = Completer<void>();
    final release = Completer<void>();
    dio.interceptors.add(
      InterceptorsWrapper(
        onResponse: (response, handler) async {
          final request = response.requestOptions;
          if (request.method == 'GET' &&
              request.path == path &&
              !received.isCompleted) {
            received.complete();
            await release.future;
          }
          handler.next(response);
        },
      ),
    );
    return (received: received.future, release: release.complete);
  }

  test('공연 삭제 응답을 해석하지 못해도 삭제 전에 보낸 상세는 최신 404를 돌려준다', () async {
    final held = holdFirstGet(_path);
    final detail = session.fetchDetail(84);
    await held.received;
    onDelete = () {
      deleted = true;
      return concertResponse(null);
    };
    try {
      await expectLater(
        session.deleteConcert(84),
        throwsA(isA<UnknownApiException>()),
      );
    } finally {
      held.release();
    }
    await expectLater(detail, errorCode('CONCERT_001'));
    expect(http.requests.last.method, 'GET');
    expect(http.requests.last.path, _path);
  });

  test('밴드 제외 처리 후 502를 받아도 먼저 보낸 명단을 다시 읽어 팀과 빈자리를 갱신한다', () async {
    final held = holdFirstGet('$_path/lineup');
    final roster = session.fetchParticipants(84);
    await held.received;
    onDelete = () {
      hasGuest = false;
      return concertResponse(null, status: 502, code: 'GATEWAY_ERROR');
    };
    try {
      await expectLater(session.removeBand(84, 21), errorCode('GATEWAY_ERROR'));
    } finally {
      held.release();
    }
    final latest = await roster;
    expect(latest.teams.map((team) => team.bandId), [9]);
    expect(latest.emptySlotCount, 1);
    expect(http.requests.last.method, 'GET');
    expect(http.requests.last.path, '$_path/lineup');
  });

  test('중복 삭제는 한 번만 보내고 서버가 거부하면 삭제하지 않고 재시도한다', () async {
    onDelete = () => concertResponse(null, status: 403, code: 'AUTH_005');
    final first = session.deleteConcert(84);
    final second = session.deleteConcert(84);
    expect(second, same(first));
    await expectLater(first, errorCode('AUTH_005'));
    expect((await session.fetchDetail(84)).concertId, 84);

    onDelete = () => concertResponse({});
    await session.deleteConcert(84);
    await expectLater(session.fetchDetail(84), errorCode('CONCERT_001'));
    expect(
      http.requests.where((r) => r.method == 'DELETE').map((r) => r.path),
      [_path, _path],
    );
    expect(http.bodies, everyElement(isNull));
  });

  test('밴드 제외의 응답이 유실되면 재시도도 서버 명단을 먼저 읽어 DELETE 반복을 막는다', () async {
    onDelete = () {
      hasGuest = false;
      return concertResponse(null);
    };
    await expectLater(
      session.removeBand(84, 21),
      throwsA(isA<UnknownApiException>()),
    );
    await expectLater(session.removeBand(84, 21), errorCode('CONCERT_007'));
    final roster = await session.fetchParticipants(84);
    expect(roster.teams.map((team) => team.bandId), [9]);
    expect(roster.emptySlotCount, 1);
    expect(
      http.requests.where((r) => r.method == 'DELETE').single.path,
      _remove,
    );
  });

  test('실제 공연은 PREPARING만 삭제할 수 있고 주최 밴드는 제외할 수 없다', () async {
    for (final value in ['RECRUITING', 'BEFORE_RECRUIT', 'SELLING', 'ENDED']) {
      status = value;
      await expectLater(session.deleteConcert(84), errorCode('CONCERT_009'));
    }
    await expectLater(session.removeBand(84, 9), errorCode('CONCERT_008'));
    expect(http.requests.where((r) => r.method == 'DELETE'), isEmpty);
  });

  test('DELETE 응답 대기 중 종료된 세션은 성공을 반환하지 않는다', () async {
    final arrived = Completer<void>();
    final release = Completer<void>();
    dio.interceptors.add(
      InterceptorsWrapper(
        onResponse: (response, handler) async {
          if (response.requestOptions.method == 'DELETE') {
            arrived.complete();
            await release.future;
          }
          handler.next(response);
        },
      ),
    );
    final deletion = expectLater(
      session.deleteConcert(84),
      errorCode('AUTH_005'),
    );
    await arrived.future;
    session.endSession();
    release.complete();
    await deletion;
    expect(http.requests.where((r) => r.method == 'DELETE'), hasLength(1));
  });

  test('실제 서버에 재합류한 밴드는 새 명단에 보이고 다시 제외할 수 있다', () async {
    onDelete = () {
      hasGuest = false;
      return concertResponse({});
    };
    await session.removeBand(84, 21);
    expect((await session.fetchParticipants(84)).teams, hasLength(1));
    hasGuest = true;
    expect((await session.fetchParticipants(84)).teams, hasLength(2));
    await session.removeBand(84, 21);
    expect(
      http.requests.where((r) => r.method == 'DELETE').map((r) => r.path),
      [_remove, _remove],
    );
  });
}
