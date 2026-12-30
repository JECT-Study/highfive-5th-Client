import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/schedules/data/repositories/schedule_repository.dart';
import 'package:highfive/features/schedules/data/services/schedule_service.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/models/schedule_failure.dart';

/// 네트워크 대신 정해진 응답을 돌려주고 받은 요청을 기록한다.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.statusCode, this.body);

  final int statusCode;
  final Map<String, Object?> body;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

(RemoteScheduleRepository, _FakeAdapter) _repository(
  int statusCode,
  Map<String, Object?> body,
) {
  final adapter = _FakeAdapter(statusCode, body);
  final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
    ..httpClientAdapter = adapter;
  return (RemoteScheduleRepository(ScheduleService(dio)), adapter);
}

Map<String, Object?> _ok(int status, Object? data) => {
  'status': status,
  'code': 'COMMON_000',
  'message': '요청이 성공했습니다.',
  'data': data,
};

Map<String, Object?> _error(int status, String code) => {
  'status': status,
  'code': code,
  'message': '오류',
  'data': null,
};

const _teamSchedule = {
  'scheduleId': 31,
  'title': '1차 합주',
  'kind': 'PRACTICE',
  'date': '2026-12-05',
  'startTime': '14:00:00',
  'endTime': '17:00:00',
  'place': '합정 연습실',
  'description': '개인 이펙터 지참',
  'visibility': 'TEAM',
  'bands': [
    {'bandId': 7, 'bandName': '소음공장'},
  ],
  'author': {
    'userId': 1,
    'nickname': '조하은',
    'profileImageUrl': 'https://cdn.example/profile/1.jpg',
  },
  'isMine': true,
};

const _allSchedule = {
  'scheduleId': 32,
  'title': '포스터 회의',
  'kind': 'MEETING',
  'date': '2026-12-09',
  'startTime': null,
  'endTime': null,
  'place': null,
  'description': null,
  'visibility': 'ALL',
  'bands': [
    {'bandId': 8, 'bandName': '오프비트'},
  ],
  'author': {'userId': 2, 'nickname': '다른 팀원', 'profileImageUrl': null},
  'isMine': false,
};

ScheduleDraft _draft({
  ScheduleVisibility visibility = ScheduleVisibility.team,
  ScheduleTime? start = const ScheduleTime(14, 0),
  ScheduleTime? end = const ScheduleTime(17, 30),
}) => ScheduleDraft(
  title: '  1차 합주 ',
  type: ScheduleType.practice,
  date: DateTime(2026, 12, 5),
  startTime: start,
  endTime: end,
  visibility: visibility,
  bandIds: const {8, 7},
  place: ' 합정 연습실 ',
  memo: ' ',
);

final _existing = ConcertSchedule(
  scheduleId: 31,
  concertId: 5,
  title: '1차 합주',
  type: ScheduleType.practice,
  date: DateTime(2026, 12, 5),
  visibility: ScheduleVisibility.team,
  authorName: '조하은',
  isMine: true,
);

void main() {
  test('그 달의 일정을 전체 범위로 읽어 모델로 바꾼다', () async {
    final (repository, adapter) = _repository(
      200,
      _ok(200, {
        'performDate': '2026-12-20',
        'startTime': '19:00:00',
        'schedules': [_teamSchedule, _allSchedule],
      }),
    );

    final schedules = await repository.fetchSchedules(5, DateTime(2026, 12));

    final request = adapter.requests.single;
    expect(request.method, 'GET');
    expect(request.path, '/api/v1/concerts/5/schedules');
    expect(request.queryParameters, {'yearMonth': '2026-12', 'scope': 'ALL'});

    final team = schedules.first;
    expect(team.scheduleId, 31);
    expect(team.concertId, 5);
    expect(team.type, ScheduleType.practice);
    expect(team.date, DateTime(2026, 12, 5));
    expect(team.startTime, const ScheduleTime(14, 0));
    expect(team.endTime, const ScheduleTime(17, 0));
    expect(team.visibility, ScheduleVisibility.team);
    expect(team.bands, [const ScheduleBand(bandId: 7, name: '소음공장')]);
    expect(team.authorName, '조하은');
    expect(team.authorBands, team.bands);
    expect(team.authorImageUrl, 'https://cdn.example/profile/1.jpg');
    expect(team.isMine, isTrue);
    expect(team.place, '합정 연습실');
    expect(team.memo, '개인 이펙터 지참');

    // 전체 공개는 공개 대상 팀 없이, 서버가 채운 밴드를 등록한 사람의 팀으로 보인다.
    final all = schedules.last;
    expect(all.visibility, ScheduleVisibility.all);
    expect(all.bands, isEmpty);
    expect(all.authorBands, [const ScheduleBand(bandId: 8, name: '오프비트')]);
    expect(all.authorImageUrl, isNull);
    expect(all.startTime, isNull);
    expect(all.place, isNull);
    expect(all.isMine, isFalse);
  });

  test('모르는 유형은 기타로 보인다', () async {
    final (repository, _) = _repository(
      200,
      _ok(200, {..._teamSchedule, 'kind': 'PARTY'}),
    );

    final schedule = await repository.fetchSchedule(5, 31);

    expect(schedule.type, ScheduleType.etc);
  });

  test('우리 팀 등록은 고른 팀과 시간을 보내고 빈 선택 항목은 null로 보낸다', () async {
    final (repository, adapter) = _repository(
      201,
      _ok(201, {'scheduleId': 41}),
    );
    final changes = <int>[];
    final subscription = repository.changes.listen(changes.add);
    addTearDown(subscription.cancel);

    final id = await repository.create(5, _draft());
    await pumpEventQueue();

    expect(id, 41);
    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.path, '/api/v1/concerts/5/schedules');
    expect(request.data, {
      'title': '1차 합주',
      'kind': 'PRACTICE',
      'date': '2026-12-05',
      'visibility': 'TEAM',
      'bandIds': [7, 8],
      'startTime': '14:00:00',
      'endTime': '17:30:00',
      'place': '합정 연습실',
      'description': null,
    });
    expect(changes, [5]);
  });

  test('전체 공개는 팀을 보내지 않고, 시작 없이 끝만 남지 않는다', () async {
    final (repository, adapter) = _repository(
      201,
      _ok(201, {'scheduleId': 41}),
    );

    await repository.create(
      5,
      _draft(visibility: ScheduleVisibility.all, start: null),
    );

    final body = adapter.requests.single.data as Map<String, Object?>;
    expect(body['visibility'], 'ALL');
    expect(body['bandIds'], isNull);
    expect(body['startTime'], isNull);
    expect(body['endTime'], isNull);
  });

  test('수정은 일정 ID로 전체 본문을 보내고 바뀐 공연을 알린다', () async {
    final (repository, adapter) = _repository(200, _ok(200, {}));
    final changes = <int>[];
    final subscription = repository.changes.listen(changes.add);
    addTearDown(subscription.cancel);

    await repository.update(_existing, _draft());
    await pumpEventQueue();

    final request = adapter.requests.single;
    expect(request.method, 'PUT');
    expect(request.path, '/api/v1/schedules/31');
    expect((request.data as Map<String, Object?>)['title'], '1차 합주');
    expect(changes, [5]);
  });

  test('삭제는 일정 ID로 보내고 바뀐 공연을 알린다', () async {
    final (repository, adapter) = _repository(200, _ok(200, {}));
    final changes = <int>[];
    final subscription = repository.changes.listen(changes.add);
    addTearDown(subscription.cancel);

    await repository.delete(_existing);
    await pumpEventQueue();

    final request = adapter.requests.single;
    expect(request.method, 'DELETE');
    expect(request.path, '/api/v1/schedules/31');
    expect(changes, [5]);
  });

  for (final (status, code, reason) in [
    (404, 'CONCERT_006', ScheduleFailureReason.missing),
    (404, 'CONCERT_001', ScheduleFailureReason.missing),
    (403, 'AUTH_005', ScheduleFailureReason.forbidden),
    (400, 'CONCERT_015', ScheduleFailureReason.failed),
    (500, 'COMMON_001', ScheduleFailureReason.failed),
  ]) {
    test('$code → ${reason.name}, 실패하면 바뀌었다고 알리지 않는다', () async {
      final (repository, _) = _repository(status, _error(status, code));
      final changes = <int>[];
      final subscription = repository.changes.listen(changes.add);
      addTearDown(subscription.cancel);

      await expectLater(
        repository.delete(_existing),
        throwsA(
          isA<ScheduleFailure>().having(
            (failure) => failure.reason,
            'reason',
            reason,
          ),
        ),
      );
      await pumpEventQueue();
      expect(changes, isEmpty);
    });
  }

  test('날짜를 읽지 못하는 응답은 실패로 알린다', () async {
    final (repository, _) = _repository(
      200,
      _ok(200, {..._teamSchedule, 'date': '12/05'}),
    );

    await expectLater(
      repository.fetchSchedule(5, 31),
      throwsA(
        isA<ScheduleFailure>().having(
          (failure) => failure.reason,
          'reason',
          ScheduleFailureReason.failed,
        ),
      ),
    );
  });
}
