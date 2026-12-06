import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../dto/withdrawal_band_dto.dart';

/// 탈퇴 확인에 쓰는 서버 호출. 인증 토큰은 공용 Dio의 AuthInterceptor가 붙인다.
///
/// 탈퇴 API는 아직 없다 (docs/api/account-withdraw.md).
class AccountService {
  AccountService(this._dio);

  final Dio _dio;

  Future<List<WithdrawalMyBandDto>> fetchMyBands(
    CancelToken cancelToken,
  ) async {
    final data = await _get('/api/v1/users/me/bands', cancelToken);
    if (data case {'bands': final List<dynamic> rows}) {
      return rows
          .cast<Map<String, dynamic>>()
          .map(WithdrawalMyBandDto.fromJson)
          .toList();
    }
    throw const FormatException('내 밴드 목록 응답 형식이 올바르지 않습니다.');
  }

  Future<WithdrawalBandMembersDto> fetchBandMembers(
    int bandId,
    CancelToken cancelToken,
  ) async {
    final data = await _get('/api/v1/bands/$bandId', cancelToken);
    if (data case final Map<String, dynamic> band) {
      return WithdrawalBandMembersDto.fromJson(band);
    }
    throw const FormatException('밴드 프로필 응답 형식이 올바르지 않습니다.');
  }

  Future<Object?> _get(String path, CancelToken cancelToken) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        path,
        cancelToken: cancelToken,
      );
      if ((response.statusCode, response.data) case (
        200,
        {'status': 200, 'code': 'COMMON_000', 'data': final data},
      )) {
        return data;
      }
      throw const FormatException('응답 형식이 올바르지 않습니다.');
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}
