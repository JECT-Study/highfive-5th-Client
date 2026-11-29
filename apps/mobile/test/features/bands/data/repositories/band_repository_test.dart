import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/bands/data/dto/band_codes_dto.dart';
import 'package:highfive/features/bands/data/dto/band_create_dto.dart';
import 'package:highfive/features/bands/data/dto/band_name_availability_dto.dart';
import 'package:highfive/features/bands/data/repositories/band_repository.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_draft.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_name_check_result.dart';

/// 서버 대신 정해진 응답이나 [error]를 돌려주고 보낸 요청을 기록한다.
class _FakeBandService extends BandService {
  _FakeBandService([this.error]) : super(Dio());

  final AppException? error;
  BandCreateRequestDto? request;
  int codesFetchCount = 0;

  @override
  Future<BandCodesDto> fetchCodes() async {
    codesFetchCount++;
    if (error case final error?) throw error;
    return const BandCodesDto(
      genres: [BandCodeDto(code: 'ROCK', name: '록')],
      positions: [BandCodeDto(code: 'VOCAL', name: '보컬')],
      careerLevels: [BandCodeDto(code: 'Y1_TO_3', name: '1~3년')],
      regions: [BandCodeDto(code: 'SEOUL', name: '서울')],
    );
  }

  @override
  Future<BandNameAvailabilityDto> checkName(String name) async {
    if (error case final error?) throw error;
    return const BandNameAvailabilityDto(
      available: false,
      reason: 'DUPLICATED',
    );
  }

  @override
  Future<BandCreateResponseDto> createBand(BandCreateRequestDto request) async {
    this.request = request;
    if (error case final error?) throw error;
    return const BandCreateResponseDto(
      bandId: 12,
      name: '새벽세시',
      inviteCode: 'K7QX',
    );
  }
}

const _draft = BandDraft(
  name: '새벽세시',
  genreCodes: ['ROCK'],
  positionCodes: ['VOCAL'],
  careerLevel: 'Y1_TO_3',
  memberCount: 4,
  regionCode: 'SEOUL',
);

void main() {
  test('선택지는 한 번만 받고 다음부터는 받아 둔 것을 돌려준다', () async {
    final service = _FakeBandService();
    final repository = BandRepository(service);

    final first = await repository.fetchOptions();
    final second = await repository.fetchOptions();

    expect(first.genres, [(code: 'ROCK', label: '록')]);
    expect(first.positions, [(code: 'VOCAL', label: '보컬')]);
    expect(first.careerLevels, [(code: 'Y1_TO_3', label: '1~3년')]);
    expect(first.regions, [(code: 'SEOUL', label: '서울')]);
    expect(second, same(first));
    expect(service.codesFetchCount, 1);
  });

  test('선택지를 못 받으면 BandFailure로 던지고, 다음에 다시 받는다', () async {
    final service = _FakeBandService(const NetworkException());
    final repository = BandRepository(service);

    await expectLater(
      repository.fetchOptions(),
      throwsA(
        isA<BandFailure>().having(
          (failure) => failure.reason,
          'reason',
          BandFailureReason.network,
        ),
      ),
    );
    await expectLater(repository.fetchOptions(), throwsA(isA<BandFailure>()));
    expect(service.codesFetchCount, 2);
  });

  test('이름 확인 결과를 모델로 돌려준다', () async {
    final repository = BandRepository(_FakeBandService());

    expect(await repository.checkName('새벽세시'), BandNameCheckResult.duplicated);
  });

  test('직접입력·소개는 앞뒤 공백을 빼고 보내고, 만든 밴드를 돌려준다', () async {
    final service = _FakeBandService();
    final repository = BandRepository(service);

    final band = await repository.createBand(
      _draft.copyWith(
        genreCodes: ['ROCK', 'ETC'],
        genreCustomName: '  시티팝 ',
        positionCodes: ['VOCAL', 'CUSTOM'],
        positionCustomName: '하모니카',
        introduction: ' 홍대 인디 밴드 ',
      ),
    );

    expect(band, (id: 12, name: '새벽세시', inviteCode: 'K7QX'));
    expect(service.request?.toJson(), {
      'name': '새벽세시',
      'genreCodes': ['ROCK', 'ETC'],
      'genreCustomName': '시티팝',
      'positionCodes': ['VOCAL', 'CUSTOM'],
      'positionCustomName': '하모니카',
      'careerLevel': 'Y1_TO_3',
      'memberCount': 4,
      'regionCode': 'SEOUL',
      'introduction': '홍대 인디 밴드',
      'profileImageUrl': null,
    });
  });

  test('직접입력을 고르지 않았으면 입력칸에 남은 값이 있어도 null로 보낸다', () async {
    final service = _FakeBandService();
    final repository = BandRepository(service);

    await repository.createBand(
      _draft.copyWith(genreCustomName: '시티팝', positionCustomName: '하모니카'),
    );

    expect(service.request?.genreCustomName, isNull);
    expect(service.request?.positionCustomName, isNull);
  });

  test('소개가 비었거나 공백뿐이면 null로 보낸다', () async {
    for (final introduction in [null, '', '   ']) {
      final service = _FakeBandService();
      final repository = BandRepository(service);

      await repository.createBand(_draft.copyWith(introduction: introduction));

      expect(service.request?.introduction, isNull, reason: '$introduction');
    }
  });

  test('서버 오류를 실패 이유로 바꾼다', () async {
    for (final (error, expected) in [
      (const NetworkException(), BandFailureReason.network),
      (
        const ApiException(statusCode: 409, code: 'BAND_001'),
        BandFailureReason.nameTaken,
      ),
      (
        const ApiException(statusCode: 400, code: 'COMMON_004'),
        BandFailureReason.invalidInput,
      ),
      (
        const ApiException(statusCode: 404, code: 'USER_005'),
        BandFailureReason.userNotFound,
      ),
      (
        const ApiException(statusCode: 500, code: 'COMMON_005'),
        BandFailureReason.unknown,
      ),
      (UnknownApiException(Exception()), BandFailureReason.unknown),
    ]) {
      final repository = BandRepository(_FakeBandService(error));

      await expectLater(
        repository.createBand(_draft),
        throwsA(
          isA<BandFailure>().having(
            (failure) => failure.reason,
            'reason',
            expected,
          ),
        ),
        reason: '$error',
      );
    }
  });

  test('이름 확인 중 연결 실패도 BandFailure로 던진다', () async {
    final repository = BandRepository(
      _FakeBandService(const NetworkException()),
    );

    await expectLater(
      repository.checkName('새벽세시'),
      throwsA(
        isA<BandFailure>().having(
          (failure) => failure.reason,
          'reason',
          BandFailureReason.network,
        ),
      ),
    );
  });
}
