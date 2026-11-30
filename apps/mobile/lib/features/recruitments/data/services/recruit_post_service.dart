import 'package:dio/dio.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/network/api_log_interceptor.dart';
import '../dto/recruit_post_create_request_dto.dart';
import '../dto/recruit_post_error_dto.dart';

/// 모집 공고 API 호출. 인증·토큰 갱신은 앱 공용 Dio가 담당한다.
class RecruitPostService {
  RecruitPostService(this._dio);

  final Dio _dio;

  /// 공연에 공고를 만들고 새 공고 ID를 돌려준다. 실패는 [RecruitPostErrorDto]로 던진다.
  Future<int> create(int concertId, RecruitPostCreateRequestDto request) async {
    try {
      final response = await _dio.post<Object?>(
        '/api/v1/concerts/$concertId/recruit-posts',
        data: request.toJson(),
        options: Options(
          followRedirects: false,
          // 공고 소개는 사용자가 쓴 글이라 로그에 남기지 않는다.
          extra: {ApiLogInterceptor.omitBody: true},
        ),
      );
      if (response.data case {
        'data': {'recruitPostId': final int recruitPostId},
      }) {
        return recruitPostId;
      }
      throw const RecruitPostErrorDto(
        UnknownApiException(FormatException('공고 작성 응답이 계약과 다릅니다.')),
      );
    } on DioException catch (error) {
      throw RecruitPostErrorDto(
        mapDioException(error),
        fieldErrors: RecruitPostErrorDto.fieldErrorsOf(error.response?.data),
      );
    }
  }
}
