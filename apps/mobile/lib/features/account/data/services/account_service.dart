import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../dto/withdrawal_check_dto.dart';

/// 탈퇴 확인·탈퇴 서버 호출. 인증 토큰은 공용 Dio의 AuthInterceptor가 붙인다.
class AccountService {
  AccountService(this._dio);

  final Dio _dio;

  /// 지금 탈퇴할 수 있는지, 무엇이 막는지, 함께 삭제될 밴드.
  Future<WithdrawalCheckDto> fetchWithdrawalCheck() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/users/me/withdrawal-check',
      );
      if ((response.statusCode, response.data) case (
        200,
        {
          'status': 200,
          'code': 'COMMON_000',
          'data': final Map<String, dynamic> data,
        },
      )) {
        return WithdrawalCheckDto.fromJson(data);
      }
      throw const FormatException('탈퇴 확인 응답 형식이 올바르지 않습니다.');
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}
