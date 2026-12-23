import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/performances/data/dto/concert_create_dto.dart';
import 'package:highfive/features/performances/data/dto/my_band_summary_dto.dart';
import 'package:highfive/features/performances/data/repositories/concert_creation_repository.dart';
import 'package:highfive/features/performances/data/repositories/local_concert_creation_repository.dart';
import 'package:highfive/features/performances/data/repositories/host_band_repository.dart';
import 'package:highfive/features/performances/data/services/host_band_service.dart';
import 'package:highfive/features/performances/data/services/concert_creation_service.dart';
import 'package:highfive/features/performances/models/concert_creation_failure.dart';
import 'package:highfive/features/performances/models/concert_draft.dart';
import 'package:highfive/features/performances/models/concert_genre.dart';
import 'package:highfive/features/performances/models/concert_venue.dart';
import 'package:highfive/features/performances/models/host_band.dart';

/// 서버 대신 받은 요청을 기록하고 정해진 오류를 던진다.
class _FakeService extends ConcertCreationService {
  _FakeService({this.error, this.hold}) : super(Dio());

  final AppException? error;
  final Completer<void>? hold;
  final started = Completer<void>();
  int calls = 0;
  ConcertCreateRequestDto? request;
  Future<void>? abandoned;

  @override
  Future<ConcertCreateResponseDto> create(
    ConcertCreateRequestDto request, {
    Future<void>? abandoned,
  }) async {
    calls++;
    if (!started.isCompleted) started.complete();
    if (hold != null) await hold!.future;
    this.request = request;
    this.abandoned = abandoned;
    if (error case final error?) throw error;
    return const ConcertCreateResponseDto(concertId: 12);
  }
}

class _HeldBandsService extends HostBandService {
  _HeldBandsService() : super(Dio());
  final responses = <Completer<List<MyBandSummaryDto>>>[];

  @override
  Future<List<MyBandSummaryDto>> fetchMyBands(CancelToken cancelToken) {
    final response = Completer<List<MyBandSummaryDto>>();
    responses.add(response);
    return response.future;
  }
}

class _ConfirmedBands extends RemoteHostBandRepository {
  _ConfirmedBands() : super(HostBandService(Dio()));

  @override
  Future<List<HostBand>> fetchHostBands() async => [_band];

  @override
  bool confirms(HostBand band) => identical(band, _band);
}

ConcertCreationRepository _remote(ConcertCreationService service) =>
    ConcertCreationRepository.remote(service, _ConfirmedBands());

const _band = HostBand.authenticated(
  id: 3,
  name: '소음공장',
  genres: [ConcertGenre.rock],
  memberCount: 4,
);

ConcertDraft _draft({
  Set<ConcertGenre> genres = const {ConcertGenre.indie, ConcertGenre.rock},
  String? genreCustomName,
  String? startTime,
  String? endTime,
  bool rentalFeeUndecided = true,
  ConcertVenue? venue,
  String rentalFee = '',
}) => ConcertDraft(
  title: ' 겨울 합동공연 ',
  genres: genres,
  genreCustomName: genreCustomName,
  venue: venue,
  recruitTeamCount: 2,
  performDate: DateTime(2026, 12, 5, 18),
  timeUndecided: startTime == null,
  startTimeText: startTime ?? '',
  endTimeText: endTime ?? '',
  rentalFeeUndecided: rentalFeeUndecided,
  rentalFeeText: rentalFee,
);

void main() {
  for (final switchAccount in [true, false]) {
    test(
      '생성 직전 ${switchAccount ? '계정 전환' : '대표 위임'}이면 POST를 보내지 않는다',
      () async {
        final service = _HeldBandsService();
        final bands = RemoteHostBandRepository(service);
        final concertService = _FakeService();
        final repository = ConcertCreationRepository.remote(
          concertService,
          bands,
        );
        const leader = MyBandSummaryDto(
          bandId: 3,
          name: '테스트',
          role: MyBandRole.leader,
        );
        const member = MyBandSummaryDto(
          bandId: 3,
          name: '테스트',
          role: MyBandRole.member,
        );
        final selection = bands.fetchHostBands();
        service.responses.single.complete([leader]);
        final band = (await selection).single;
        final blocked = expectLater(
          repository.create(band, _draft()),
          throwsA(isA<ConcertCreationFailure>()),
        );
        if (switchAccount) {
          repository.clearSession();
          final newSession = bands.fetchHostBands();
          service.responses[2].complete([leader]);
          final currentBand = (await newSession).single;
          expect(bands.confirms(currentBand), isTrue);
        }
        service.responses[1].complete([switchAccount ? leader : member]);
        await blocked;
        expect(bands.confirms(band), isFalse);
        expect(concertService.calls, 0);
      },
    );
  }

  test('POST 후 계정이 바뀌면 이전 성공 ID를 버린다', () async {
    final hold = Completer<void>();
    final service = _FakeService(hold: hold);
    final repository = _remote(service);
    final blocked = expectLater(
      repository.create(_band, _draft()),
      throwsA(isA<ConcertCreationFailure>()),
    );
    await service.started.future;
    repository.clearSession();
    hold.complete();
    await blocked;
    expect(repository.blockReasonFor(_band), isNull);
  });

  test('임시 밴드는 같은 숫자의 실제 ID가 있어도 원격 호출 없이 로컬에만 만든다', () async {
    final local = LocalConcertCreationRepository();
    final repository = ConcertCreationRepository(local: local);
    const fixture = HostBand(
      id: 3,
      name: '임시 밴드',
      genres: [ConcertGenre.rock],
      memberCount: 4,
    );
    final draft = _draft();

    final id = await repository.create(fixture, draft);

    expect(id, -1);
    expect(local.concerts[id]?.band, same(fixture));
    expect(local.concerts[id]?.draft, same(draft));
  });

  test('고른 밴드를 주최 팀으로 정리한 요청을 보내고 서버가 만든 공연 ID를 돌려준다', () async {
    final service = _FakeService();

    final concertId = await _remote(service)
        .create(_band, _draft(genreCustomName: '이전입력'));

    expect(concertId, 12);
    expect(service.request?.toJson(), {
      'bandId': 3,
      'title': '겨울 합동공연',
      'genres': ['ROCK', 'INDIE'],
      'genreCustomName': null,
      'recruitTeamCount': 2,
      'performDate': '2026-12-05',
      'rentalFee': null,
    });
  });

  test('고른 시작·종료 시간을 서버 형식으로 함께 보낸다', () async {
    final service = _FakeService();
    await _remote(service)
        .create(_band, _draft(startTime: '18:30', endTime: '21:00'));

    final body = service.request!.toJson();
    expect(body['startTime'], '18:30:00');
    expect(body['endTime'], '21:00:00');
  });

  test('위치 확인에서 확정한 주소·지역과 위경도를 함께 보낸다', () async {
    const venue = ConcertVenue(
      name: ' 롤링홀 ',
      address: ' 서울 마포구 어울마당로 35 ',
      latitude: 37.5484,
      longitude: 126.9201,
      region: 'SEOUL',
    );
    final service = _FakeService();
    await _remote(service)
        .create(_band, _draft(venue: venue.withAddressDetail(' 지하 1층 ')));

    expect(service.request!.toJson(), {
      'bandId': 3,
      'title': '겨울 합동공연',
      'genres': ['ROCK', 'INDIE'],
      'genreCustomName': null,
      'recruitTeamCount': 2,
      'performDate': '2026-12-05',
      'rentalFee': null,
      'place': '롤링홀',
      'address': '서울 마포구 어울마당로 35 지하 1층',
      'region': 'SEOUL',
      'latitude': 37.5484,
      'longitude': 126.9201,
    });
  });

  test('한쪽 좌표가 없거나 범위를 벗어나면 두 좌표 모두 보내지 않는다', () async {
    for (final (lat, lng) in <(double?, double?)>[
      (37, null),
      (null, 127),
      (91, 126),
      (37, -181),
      (double.nan, 126),
    ]) {
      final service = _FakeService();
      await _remote(service).create(
        _band,
        _draft(
          venue: ConcertVenue(
            name: '공연장',
            address: '',
            latitude: lat,
            longitude: lng,
          ),
        ),
      );
      final body = service.request!.toJson();
      expect(body.keys, isNot(contains('latitude')));
      expect(body.keys, isNot(contains('longitude')));
    }
  });

  test('장소명만 있는 결과는 빈 주소를 보내지 않는다', () async {
    final service = _FakeService();
    await _remote(service).create(
      _band,
      _draft(
        venue: const ConcertVenue(name: '클럽', address: ' '),
      ),
    );

    final body = service.request!.toJson();
    expect(body['place'], '클럽');
    expect(body.containsKey('address'), isFalse);
  });

  test('직접입력을 고르면 장르 코드와 공백을 제거한 이름을 한 본문에 보낸다', () async {
    final service = _FakeService();
    await _remote(service).create(
      _band,
      _draft(
        genres: const {ConcertGenre.etc, ConcertGenre.rock},
        genreCustomName: ' 퓨전Jazz2 ',
      ),
    );

    final body = service.request!.toJson();
    expect(body['genres'], ['ROCK', 'ETC']);
    expect(body['genreCustomName'], '퓨전Jazz2');
  });

  test('화면이 닫힘을 알리는 신호를 Service까지 그대로 넘긴다', () async {
    final service = _FakeService();
    final abandoned = Completer<void>();

    await _remote(service).create(_band, _draft(), abandoned: abandoned.future);

    abandoned.complete();
    await service.abandoned;
  });

  test('대관비를 적었으면 원 단위 숫자로 보낸다', () async {
    final service = _FakeService();

    await _remote(service)
        .create(_band, _draft(rentalFeeUndecided: false, rentalFee: '500000'));

    expect(service.request?.rentalFee, 500000);
  });

  test('서버 오류를 화면이 쓰는 실패 이유로 바꾼다', () async {
    final cases = <AppException, ConcertCreationFailureReason>{
      const NetworkException(): ConcertCreationFailureReason.network,
      const ApiException(statusCode: 400, code: 'COMMON_004'):
          ConcertCreationFailureReason.invalidInput,
      const ApiException(statusCode: 400, code: 'COMMON_001'):
          ConcertCreationFailureReason.invalidInput,
      const ApiException(statusCode: 400, code: 'CONCERT_010'):
          ConcertCreationFailureReason.invalidInput,
      const ApiException(statusCode: 400, code: 'CONCERT_002'):
          ConcertCreationFailureReason.pastDate,
      const ApiException(statusCode: 403, code: 'AUTH_005'):
          ConcertCreationFailureReason.forbidden,
      const ApiException(statusCode: 401, code: 'AUTH_001'):
          ConcertCreationFailureReason.rejected,
      const ApiException(statusCode: 500):
          ConcertCreationFailureReason.uncertain,
      const ApiException(statusCode: 500, code: 'COMMON_001'):
          ConcertCreationFailureReason.uncertain,
      const ApiException(statusCode: 302, code: 'COMMON_001'):
          ConcertCreationFailureReason.uncertain,
      const ApiException(statusCode: null):
          ConcertCreationFailureReason.uncertain,
      const UnknownApiException(DioExceptionType.receiveTimeout):
          ConcertCreationFailureReason.uncertain,
    };

    for (final MapEntry(key: error, value: reason) in cases.entries) {
      await expectLater(
        _remote(_FakeService(error: error)).create(_band, _draft()),
        throwsA(
          isA<ConcertCreationFailure>()
              .having((f) => f.reason, 'reason', reason)
              .having((f) => f.cause, 'cause', error),
        ),
        reason: '$error',
      );
    }
  });

  test('결과 불명은 화면을 새로 열어도 같은 밴드의 원격 생성을 다시 보내지 않는다', () async {
    for (final error in [
      const UnknownApiException(DioExceptionType.receiveTimeout),
      const ApiException(statusCode: 500, code: 'COMMON_001'),
      const ApiException(statusCode: 302, code: 'COMMON_001'),
    ]) {
      final service = _FakeService(error: error);
      final repository = _remote(service);

      await expectLater(
        repository.create(_band, _draft()),
        throwsA(isA<ConcertCreationFailure>()),
      );
      service.request = null;

      await expectLater(
        repository.create(_band, _draft()),
        throwsA(
          isA<ConcertCreationFailure>().having(
            (failure) => failure.reason,
            'reason',
            ConcertCreationFailureReason.uncertain,
          ),
        ),
      );
      expect(service.request, isNull);
      expect(service.calls, 1, reason: '$error');
    }
  });
}
