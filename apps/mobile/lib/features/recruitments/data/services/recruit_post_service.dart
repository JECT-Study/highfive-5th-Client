import 'package:dio/dio.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_error_mapper.dart';
import '../dto/recruit_band_list_dto.dart';
import '../dto/recruit_post_create_request_dto.dart';
import '../dto/recruit_post_detail_dto.dart';
import '../dto/recruit_post_error_dto.dart';
import '../dto/recruit_post_list_dto.dart';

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
        options: Options(followRedirects: false),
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

  /// 공고 하나를 읽는다. 실패는 [RecruitPostErrorDto]로 던진다.
  Future<RecruitPostDetailDto> fetch(int recruitPostId) async {
    try {
      final response = await _dio.get<Object?>(
        '/api/v1/recruit-posts/$recruitPostId',
        options: Options(followRedirects: false),
      );
      if (response.data case {'data': final Map<String, dynamic> data}) {
        final dto = RecruitPostDetailDto.fromJson(data);
        if (dto.recruitPostId == recruitPostId) return dto;
      }
      throw const FormatException('요청한 공고의 상세 응답이 아닙니다.');
    } on DioException catch (error) {
      throw RecruitPostErrorDto(mapDioException(error));
    } on TypeError catch (error) {
      throw RecruitPostErrorDto(UnknownApiException(error));
    } on FormatException catch (error) {
      throw RecruitPostErrorDto(UnknownApiException(error));
    }
  }

  /// 공고 목록 한 페이지(최신 등록순). [page]는 1부터. 빈 조건은 보내지 않는다.
  /// 실패는 [RecruitPostErrorDto]로 던진다.
  Future<RecruitPostListDto> fetchList({
    String? region,
    List<String> genres = const [],
    List<String> careerLevels = const [],
    String keyword = '',
    bool hideClosed = false,
    required int page,
    required int size,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/api/v1/recruit-posts',
        queryParameters: {
          'region': ?region,
          if (genres.isNotEmpty) 'genre': genres,
          if (careerLevels.isNotEmpty) 'careerLevel': careerLevels,
          if (keyword.isNotEmpty) 'keyword': keyword,
          if (hideClosed) 'hideClosed': true,
          'page': page,
          'size': size,
        },
        options: Options(
          followRedirects: false,
          // 서버는 여러 값을 같은 이름 반복으로 받는다 (genre=ROCK&genre=INDIE).
          listFormat: ListFormat.multi,
        ),
      );
      if (response.data case {'data': final Map<String, dynamic> data}) {
        return RecruitPostListDto.fromJson(data);
      }
      throw const FormatException('공고 목록 응답이 계약과 다릅니다.');
    } on DioException catch (error) {
      throw RecruitPostErrorDto(
        mapDioException(error),
        fieldErrors: RecruitPostErrorDto.fieldErrorsOf(error.response?.data),
      );
    } on TypeError catch (error) {
      throw RecruitPostErrorDto(UnknownApiException(error));
    } on FormatException catch (error) {
      throw RecruitPostErrorDto(UnknownApiException(error));
    }
  }

  /// 팀 검색 한 페이지(최신 등록순). [keyword]는 밴드 이름에서 찾는다. 빈 조건은 보내지 않는다.
  /// 실패는 [RecruitPostErrorDto]로 던진다.
  Future<RecruitBandListDto> fetchBands({
    String? region,
    List<String> genres = const [],
    List<String> careerLevels = const [],
    String keyword = '',
    required int page,
    required int size,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/api/v1/recruit-posts/bands',
        queryParameters: {
          'region': ?region,
          if (genres.isNotEmpty) 'genre': genres,
          if (careerLevels.isNotEmpty) 'careerLevel': careerLevels,
          if (keyword.isNotEmpty) 'keyword': keyword,
          'page': page,
          'size': size,
        },
        options: Options(followRedirects: false, listFormat: ListFormat.multi),
      );
      if (response.data case {'data': final Map<String, dynamic> data}) {
        return RecruitBandListDto.fromJson(data);
      }
      throw const FormatException('팀 검색 응답이 계약과 다릅니다.');
    } on DioException catch (error) {
      throw RecruitPostErrorDto(
        mapDioException(error),
        fieldErrors: RecruitPostErrorDto.fieldErrorsOf(error.response?.data),
      );
    } on TypeError catch (error) {
      throw RecruitPostErrorDto(UnknownApiException(error));
    } on FormatException catch (error) {
      throw RecruitPostErrorDto(UnknownApiException(error));
    }
  }

  /// 내 찜 목록 한 페이지(최근 찜 순). [page]는 1부터. 마감 공고는 남고 삭제된 공고는 빠진다.
  /// 응답 모양은 공고 목록과 같다. 실패는 [RecruitPostErrorDto]로 던진다.
  Future<RecruitPostListDto> fetchFavorites({
    required int page,
    required int size,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/api/v1/users/me/recruit-post-favorites',
        queryParameters: {'page': page, 'size': size},
        options: Options(followRedirects: false),
      );
      if (response.data case {'data': final Map<String, dynamic> data}) {
        return RecruitPostListDto.fromJson(data);
      }
      throw const FormatException('찜 목록 응답이 계약과 다릅니다.');
    } on DioException catch (error) {
      throw RecruitPostErrorDto(mapDioException(error));
    } on TypeError catch (error) {
      throw RecruitPostErrorDto(UnknownApiException(error));
    } on FormatException catch (error) {
      throw RecruitPostErrorDto(UnknownApiException(error));
    }
  }

  /// 공연 지역 선택지 (`GET /api/v1/codes?types=REGION`, 시·도 단위).
  /// 실패는 [RecruitPostErrorDto]로 던진다.
  Future<List<({String code, String name})>> fetchRegions() async {
    try {
      final response = await _dio.get<Object?>(
        '/api/v1/codes',
        queryParameters: {'types': 'REGION'},
        options: Options(followRedirects: false),
      );
      if (response.data case {
        'data': {'REGION': final List<Object?> regions},
      }) {
        return [
          for (final region in regions)
            if (region case {
              'code': final String code,
              'name': final String name,
            })
              (code: code, name: name),
        ];
      }
      throw const FormatException('지역 코드 응답이 계약과 다릅니다.');
    } on DioException catch (error) {
      throw RecruitPostErrorDto(mapDioException(error));
    } on FormatException catch (error) {
      throw RecruitPostErrorDto(UnknownApiException(error));
    }
  }

  /// 공고를 찜한다. 이미 찜했어도 성공한다.
  Future<void> addFavorite(int recruitPostId) => _write(
    () => _dio.put<Object?>(
      '/api/v1/recruit-posts/$recruitPostId/favorite',
      options: _writeOptions,
    ),
  );

  /// 공고 찜을 푼다. 찜하지 않았거나 지워진 공고여도 성공한다.
  Future<void> removeFavorite(int recruitPostId) => _write(
    () => _dio.delete<Object?>(
      '/api/v1/recruit-posts/$recruitPostId/favorite',
      options: _writeOptions,
    ),
  );

  /// 공고 내용을 통째로 바꾼다. 본문은 작성과 같다.
  Future<void> update(int recruitPostId, RecruitPostCreateRequestDto request) =>
      _write(
        () => _dio.put<Object?>(
          '/api/v1/recruit-posts/$recruitPostId',
          data: request.toJson(),
          options: _writeOptions,
        ),
      );

  /// 공고를 직접 마감한다. 다시 여는 기능은 없다.
  Future<void> close(int recruitPostId) => _write(
    () => _dio.post<Object?>(
      '/api/v1/recruit-posts/$recruitPostId/close',
      options: _writeOptions,
    ),
  );

  /// 공고를 지운다. 서버는 삭제 상태로만 남긴다.
  Future<void> delete(int recruitPostId) => _write(
    () => _dio.delete<Object?>(
      '/api/v1/recruit-posts/$recruitPostId',
      options: _writeOptions,
    ),
  );

  static Options get _writeOptions => Options(followRedirects: false);

  /// 성공 본문(`data: {}`)은 쓰지 않는다. 2xx면 성공으로 본다.
  Future<void> _write(Future<Response<Object?>> Function() send) async {
    try {
      await send();
    } on DioException catch (error) {
      throw RecruitPostErrorDto(
        mapDioException(error),
        fieldErrors: RecruitPostErrorDto.fieldErrorsOf(error.response?.data),
      );
    }
  }
}
