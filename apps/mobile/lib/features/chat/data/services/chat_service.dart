import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/network/api_log_interceptor.dart';
import '../../../../core/network/api_response.dart';
import '../dto/chat_dto.dart';

/// 채팅 REST 호출 (docs/api/chat.md). 액세스 토큰은 `AuthInterceptor`가 붙인다.
/// 오류는 `AppException`으로 바꿔 던진다. 메시지 보내기는 REST로만 한다.
class ChatService {
  ChatService(this._dio);

  final Dio _dio;
  final _cancelToken = CancelToken();
  final _options = Options(extra: {ApiLogInterceptor.omitBodyKey: true});

  static const _rooms = '/api/v1/chat-rooms';

  /// 저장소 세션이 끝나면 진행 중인 호출과 이후 호출을 모두 취소한다.
  void dispose() => _cancelToken.cancel();

  /// 공고에 문의한다. 새 방이면 201, 이미 문의한 공고면 200으로 기존 방을 준다.
  Future<InquiryCreatedDto> createInquiry({
    required int recruitPostId,
    required int bandId,
  }) => _call(
    () => _dio.post<Map<String, dynamic>>(
      '$_rooms/inquiries',
      data: {'recruitPostId': recruitPostId, 'bandId': bandId},
      cancelToken: _cancelToken,
      options: _options,
    ),
    InquiryCreatedDto.fromJson,
  );

  /// 메시지함 한 쪽. 최근 활동순, [page]는 1부터.
  Future<ChatRoomPageDto> fetchRooms({required int page, required int size}) =>
      _call(
        () => _dio.get<Map<String, dynamic>>(
          _rooms,
          queryParameters: {'page': page, 'size': size},
          cancelToken: _cancelToken,
          options: _options,
        ),
        ChatRoomPageDto.fromJson,
      );

  Future<ChatRoomDetailDto> fetchRoom(int roomId) => _call(
    () => _dio.get<Map<String, dynamic>>(
      '$_rooms/$roomId',
      cancelToken: _cancelToken,
      options: _options,
    ),
    ChatRoomDetailDto.fromJson,
  );

  /// 메시지를 최신순으로 받는다. [before]는 앞 응답의 `nextCursor`.
  Future<ChatMessagePageDto> fetchMessages(
    int roomId, {
    required int size,
    int? before,
  }) => _call(
    () => _dio.get<Map<String, dynamic>>(
      '$_rooms/$roomId/messages',
      queryParameters: {'before': ?before, 'size': size},
      cancelToken: _cancelToken,
      options: _options,
    ),
    ChatMessagePageDto.fromJson,
  );

  /// 저장된 메시지를 돌려준다. 같은 메시지가 WebSocket 구독으로도 한 번 더 온다.
  Future<ChatMessageDto> sendMessage(int roomId, {required String content}) =>
      _call(
        () => _dio.post<Map<String, dynamic>>(
          '$_rooms/$roomId/messages',
          data: {'content': content},
          cancelToken: _cancelToken,
          options: _options,
        ),
        ChatMessageDto.fromJson,
      );

  /// 수락하고 ACCEPTED 시스템 메시지를 돌려준다.
  Future<ChatMessageDto> accept(int roomId) => _call(
    () => _dio.post<Map<String, dynamic>>(
      '$_rooms/$roomId/accept',
      cancelToken: _cancelToken,
      options: _options,
    ),
    ChatMessageDto.fromJson,
  );

  /// 거절하고 REJECTED 시스템 메시지를 돌려준다.
  Future<ChatMessageDto> reject(int roomId) => _call(
    () => _dio.post<Map<String, dynamic>>(
      '$_rooms/$roomId/reject',
      cancelToken: _cancelToken,
      options: _options,
    ),
    ChatMessageDto.fromJson,
  );

  Future<T> _call<T>(
    Future<Response<Map<String, dynamic>>> Function() request,
    T Function(Map<String, dynamic> data) fromData,
  ) async {
    try {
      final response = await request();
      return ApiResponse.fromJson(
        response.data!,
        (data) => fromData(data! as Map<String, dynamic>),
      ).data;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}
