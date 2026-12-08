import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/bands/data/dto/band_codes_dto.dart';
import 'package:highfive/features/bands/data/dto/band_join_dto.dart';
import 'package:highfive/features/bands/data/repositories/band_join_repository.dart';
import 'package:highfive/features/bands/data/repositories/band_repository.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_failure.dart';

const _previewDto = BandPreviewResponseDto(
  bandId: 12,
  name: '소음공장',
  profileImageUrl: 'https://example.com/band.png',
  leaderNickname: '김스피커',
  genreCodes: ['ROCK', 'INDIE'],
  genreCustomName: null,
  careerLevel: 'Y1_TO_3',
  introduction: '  홍대에서 활동하는 4인조 락 밴드예요.  ',
);

/// 서버 대신 정해진 응답이나 [error]를 돌려주고 보낸 요청을 기록한다.
/// 선택지는 장르·연주 기간 이름을 붙이는 데 쓴다.
class _FakeBandService extends BandService {
  _FakeBandService({this.error, this.previewDto = _previewDto}) : super(Dio());

  final AppException? error;
  final BandPreviewResponseDto previewDto;
  BandJoinRequestDto? request;
  String? previewCode;

  @override
  Future<BandCodesDto> fetchCodes() async => const BandCodesDto(
    genres: [
      BandCodeDto(code: 'ROCK', name: '록'),
      BandCodeDto(code: 'INDIE', name: '인디'),
      BandCodeDto(code: 'ETC', name: '기타'),
    ],
    positions: [],
    careerLevels: [BandCodeDto(code: 'Y1_TO_3', name: '1~3년')],
    regions: [],
  );

  @override
  Future<BandPreviewResponseDto> preview(String inviteCode) async {
    previewCode = inviteCode;
    if (error case final error?) throw error;
    return previewDto;
  }

  @override
  Future<BandJoinResponseDto> join(BandJoinRequestDto request) async {
    this.request = request;
    if (error case final error?) throw error;
    return const BandJoinResponseDto(bandId: 12, name: '소음공장');
  }
}

BandJoinRepository _repository(_FakeBandService service) =>
    BandJoinRepository(service, BandRepository(service));

/// 서버 오류 → 실패 이유. 확인과 합류가 같은 표를 쓴다.
const _failures = [
  (NetworkException(), BandFailureReason.network),
  (
    ApiException(statusCode: 404, code: 'BAND_002'),
    BandFailureReason.inviteNotFound,
  ),
  (
    ApiException(statusCode: 409, code: 'BAND_003'),
    BandFailureReason.alreadyMember,
  ),
  (
    ApiException(statusCode: 400, code: 'COMMON_004'),
    BandFailureReason.invalidInput,
  ),
  (
    ApiException(statusCode: 404, code: 'USER_005'),
    BandFailureReason.userNotFound,
  ),
  (
    ApiException(statusCode: 401, code: 'AUTH_004'),
    BandFailureReason.userNotFound,
  ),
  (
    ApiException(statusCode: 500, code: 'COMMON_001'),
    BandFailureReason.unknown,
  ),
];

Matcher _throwsReason(BandFailureReason reason) => throwsA(
  isA<BandFailure>().having((failure) => failure.reason, 'reason', reason),
);

void main() {
  group('preview', () {
    test('방 코드로 찾은 밴드의 장르·연주 기간을 표시 이름으로 바꾼다', () async {
      final service = _FakeBandService();

      final band = await _repository(service).preview('K7QX');

      expect(service.previewCode, 'K7QX');
      expect(band.id, 12);
      expect(band.name, '소음공장');
      expect(band.profileImageUrl, 'https://example.com/band.png');
      expect(band.leaderNickname, '김스피커');
      expect(band.genres, ['록', '인디']);
      expect(band.careerLevel, '1~3년 연주');
      expect(band.introduction, '홍대에서 활동하는 4인조 락 밴드예요.');
    });

    test('기타 장르는 직접 입력 값, 모르는 코드는 빼고, 빈 대표자는 null로 둔다', () async {
      final service = _FakeBandService(
        previewDto: const BandPreviewResponseDto(
          bandId: 12,
          name: '소음공장',
          profileImageUrl: null,
          leaderNickname: '  ',
          genreCodes: ['ETC', 'NEW_GENRE'],
          genreCustomName: '시티팝',
          careerLevel: 'NEW_LEVEL',
          introduction: '소개',
        ),
      );

      final band = await _repository(service).preview('K7QX');

      expect(band.profileImageUrl, isNull);
      expect(band.leaderNickname, isNull);
      expect(band.genres, ['시티팝']);
      expect(band.careerLevel, isNull);
    });

    for (final (error, reason) in _failures) {
      test('$error → ${reason.name}', () {
        expect(
          _repository(_FakeBandService(error: error)).preview('K7QX'),
          _throwsReason(reason),
        );
      });
    }
  });

  group('join', () {
    test('방 코드를 보내고 합류한 밴드를 돌려준다', () async {
      final service = _FakeBandService();

      final joined = await _repository(service).join('K7QX');

      expect(service.request?.inviteCode, 'K7QX');
      expect(joined, (id: 12, name: '소음공장'));
    });

    for (final (error, reason) in _failures) {
      test('$error → ${reason.name}', () {
        expect(
          _repository(_FakeBandService(error: error)).join('K7QX'),
          _throwsReason(reason),
        );
      });
    }
  });
}
