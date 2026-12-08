import 'package:dio/dio.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_error_mapper.dart';
import '../dto/feed_comment_dto.dart';
import '../dto/feed_error_dto.dart';
import '../dto/feed_post_dto.dart';
import '../dto/feed_write_request_dto.dart';

/// 공연 피드 글·하트·댓글 API 호출. 인증·토큰 갱신은 앱 공용 Dio가 담당한다.
/// 실패는 모두 [FeedErrorDto]로 던진다.
class FeedService {
  FeedService(this._dio);

  final Dio _dio;

  /// 공지를 뺀 글 한 페이지. [scope]는 `ALL`/`TEAM`, [sort]는 `LATEST`/`OLDEST`, [page]는 1부터.
  Future<FeedListPageDto> fetchFeeds(
    int concertId, {
    required String scope,
    required String sort,
    required int page,
    required int size,
  }) => _read(
    () => _dio.get<Object?>(
      '/api/v1/concerts/$concertId/feeds',
      queryParameters: {
        'scope': scope,
        'sort': sort,
        'page': page,
        'size': size,
      },
      options: _options,
    ),
    FeedListPageDto.fromJson,
  );

  /// 공지 한 페이지 (늘 최신순).
  Future<FeedNoticePageDto> fetchNotices(
    int concertId, {
    required String scope,
    required int page,
    required int size,
  }) => _read(
    () => _dio.get<Object?>(
      '/api/v1/concerts/$concertId/feeds/notices',
      queryParameters: {'scope': scope, 'page': page, 'size': size},
      options: _options,
    ),
    FeedNoticePageDto.fromJson,
  );

  /// 글 한 건 (본문 전체, 사진·파일·링크). 댓글은 [fetchComments]로 따로 읽는다.
  Future<FeedDetailDto> fetchDetail(int feedId) => _read(
    () => _dio.get<Object?>('/api/v1/feeds/$feedId', options: _options),
    FeedDetailDto.fromJson,
  );

  /// 공연 피드에 글을 쓰고 새 글 ID를 돌려준다.
  Future<int> create(int concertId, FeedWriteRequestDto request) => _read(
    () => _dio.post<Object?>(
      '/api/v1/concerts/$concertId/feeds',
      data: request.toJson(),
      options: _options,
    ),
    (data) => switch (data) {
      {'feedId': final int feedId} => feedId,
      _ => throw const FormatException('피드 글 작성 응답이 계약과 다릅니다.'),
    },
  );

  /// 글을 통째로 바꾼다. 본문은 작성과 같다.
  Future<void> update(int feedId, FeedWriteRequestDto request) => _write(
    () => _dio.put<Object?>(
      '/api/v1/feeds/$feedId',
      data: request.toJson(),
      options: _options,
    ),
  );

  /// 글을 지운다. 댓글·하트도 함께 지워진다 (영구 삭제).
  Future<void> delete(int feedId) => _write(
    () => _dio.delete<Object?>('/api/v1/feeds/$feedId', options: _options),
  );

  /// 하트를 누르거나([reacted]) 취소하고 바뀐 하트 수를 돌려준다. 같은 요청을 여러 번 보내도 결과가 같다.
  Future<int> setReaction(int feedId, {required bool reacted}) => _read(
    () => reacted
        ? _dio.put<Object?>('/api/v1/feeds/$feedId/reaction', options: _options)
        : _dio.delete<Object?>(
            '/api/v1/feeds/$feedId/reaction',
            options: _options,
          ),
    (data) => switch (data) {
      {'reactionCount': final int count} => count,
      _ => throw const FormatException('하트 응답이 계약과 다릅니다.'),
    },
  );

  /// 댓글 한 페이지(오래된 순). [page]는 1부터.
  Future<FeedCommentPageDto> fetchComments(
    int feedId, {
    required int page,
    required int size,
  }) => _read(
    () => _dio.get<Object?>(
      '/api/v1/feeds/$feedId/comments',
      queryParameters: {'page': page, 'size': size},
      options: _options,
    ),
    FeedCommentPageDto.fromJson,
  );

  /// 댓글을 달고 새 댓글 ID를 돌려준다.
  Future<int> createComment(int feedId, String body) => _read(
    () => _dio.post<Object?>(
      '/api/v1/feeds/$feedId/comments',
      data: {'body': body},
      options: _options,
    ),
    (data) => switch (data) {
      {'commentId': final int commentId} => commentId,
      _ => throw const FormatException('댓글 작성 응답이 계약과 다릅니다.'),
    },
  );

  /// 내 댓글을 지운다.
  Future<void> deleteComment(int feedId, int commentId) => _write(
    () => _dio.delete<Object?>(
      '/api/v1/feeds/$feedId/comments/$commentId',
      options: _options,
    ),
  );

  static Options get _options => Options(followRedirects: false);

  /// 응답의 `data`를 [parse]로 읽는다. 모양이 다르면 [UnknownApiException]으로 본다.
  Future<T> _read<T>(
    Future<Response<Object?>> Function() send,
    T Function(Map<String, dynamic> data) parse,
  ) async {
    try {
      final response = await send();
      if (response.data case {'data': final Map<String, dynamic> data}) {
        return parse(data);
      }
      throw const FormatException('피드 응답이 계약과 다릅니다.');
    } on DioException catch (error) {
      throw FeedErrorDto(
        mapDioException(error),
        fieldErrors: FeedErrorDto.fieldErrorsOf(error.response?.data),
      );
    } on TypeError catch (error) {
      throw FeedErrorDto(UnknownApiException(error));
    } on FormatException catch (error) {
      throw FeedErrorDto(UnknownApiException(error));
    }
  }

  /// 성공 본문(`data: {}`)은 쓰지 않는다. 2xx면 성공으로 본다.
  Future<void> _write(Future<Response<Object?>> Function() send) async {
    try {
      await send();
    } on DioException catch (error) {
      throw FeedErrorDto(
        mapDioException(error),
        fieldErrors: FeedErrorDto.fieldErrorsOf(error.response?.data),
      );
    }
  }
}
