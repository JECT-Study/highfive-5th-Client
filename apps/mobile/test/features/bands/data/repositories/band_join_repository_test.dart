import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/bands/data/dto/band_join_dto.dart';
import 'package:highfive/features/bands/data/repositories/band_join_repository.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_failure.dart';

/// 서버 대신 정해진 응답이나 [error]를 돌려주고 보낸 요청을 기록한다.
class _FakeBandService extends BandService {
  _FakeBandService([this.error]) : super(Dio());

  final AppException? error;
  BandJoinRequestDto? request;

  @override
  Future<BandJoinResponseDto> join(BandJoinRequestDto request) async {
    this.request = request;
    if (error case final error?) throw error;
    return const BandJoinResponseDto(bandId: 12, name: '소음공장');
  }
}

void main() {
  test('방 코드를 보내고 합류한 밴드를 돌려준다', () async {
    final service = _FakeBandService();

    final joined = await BandJoinRepository(service).join('K7QX');

    expect(service.request?.inviteCode, 'K7QX');
    expect(joined, (id: 12, name: '소음공장'));
  });

  for (final (error, reason) in [
    (const NetworkException(), BandFailureReason.network),
    (
      const ApiException(statusCode: 404, code: 'BAND_002'),
      BandFailureReason.inviteNotFound,
    ),
    (
      const ApiException(statusCode: 409, code: 'BAND_003'),
      BandFailureReason.alreadyMember,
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
      const ApiException(statusCode: 500, code: 'COMMON_001'),
      BandFailureReason.unknown,
    ),
  ]) {
    test('$error → ${reason.name}', () {
      expect(
        BandJoinRepository(_FakeBandService(error)).join('K7QX'),
        throwsA(
          isA<BandFailure>().having(
            (failure) => failure.reason,
            'reason',
            reason,
          ),
        ),
      );
    });
  }
}
