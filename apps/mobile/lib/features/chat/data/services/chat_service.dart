import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/network/api_response.dart';
import '../dto/chat_dto.dart';

/// 채팅 REST 호출 (docs/api/chat.md). 액세스 토큰은 `AuthInterceptor`가 붙인다.
/// 오류는 `AppException`으로 바꿔 던진다. 메시지 보내기는 REST로만 한다.
class ChatService {
  ChatService(this._dio);

  final Dio _dio;
  final _cancelToken = CancelToken();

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
    ),
    InquiryCreatedDto.fromJson,
  );

  Future<InquiryCreatedDto> createBandInquiry({
    required int targetBandId,
    required int bandId,
  }) => _call(
    () => _dio.post<Map<String, dynamic>>(
      '$_rooms/band-inquiries',
      data: {'targetBandId': targetBandId, 'bandId': bandId},
      cancelToken: _cancelToken,
    ),
    InquiryCreatedDto.fromJson,
  );

  /// 메시지함 한 쪽. 최근 활동순, [page]는 1부터.
  Future<ChatRoomPageDto> fetchRooms({
    required int page,
    required int size,
    String tab = 'ALL',
  }) => _call(
    () => _dio.get<Map<String, dynamic>>(
      _rooms,
      queryParameters: {'page': page, 'size': size, 'tab': tab},
      cancelToken: _cancelToken,
    ),
    ChatRoomPageDto.fromJson,
  );

  Future<void> leaveRoom(int roomId) => _send(
    () => _dio.post<Map<String, dynamic>>(
      '$_rooms/$roomId/leave',
      cancelToken: _cancelToken,
    ),
    (_) {},
  );

  Future<ChatRoomDetailDto> fetchRoom(int roomId) => _call(
    () => _dio.get<Map<String, dynamic>>(
      '$_rooms/$roomId',
      cancelToken: _cancelToken,
    ),
    ChatRoomDetailDto.fromJson,
  );

  Future<ChatRoomDetailDto> fetchConcertRoom(int concertId) => _call(
    () => _dio.get<Map<String, dynamic>>(
      '$_rooms/concerts/$concertId',
      cancelToken: _cancelToken,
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
    ),
    ChatMessagePageDto.fromJson,
  );

  /// 저장된 메시지를 돌려준다. 같은 메시지가 WebSocket 구독으로도 한 번 더 온다.
  Future<ChatMessageDto> sendMessage(
    int roomId, {
    required String content,
    int? bandId,
  }) => _call(
    () => _dio.post<Map<String, dynamic>>(
      '$_rooms/$roomId/messages',
      data: {'content': content, 'bandId': ?bandId},
      cancelToken: _cancelToken,
    ),
    ChatMessageDto.fromJson,
  );

  /// 수락하고 ACCEPTED 시스템 메시지를 돌려준다.
  Future<ChatMessageDto> accept(int roomId) => _call(
    () => _dio.post<Map<String, dynamic>>(
      '$_rooms/$roomId/accept',
      cancelToken: _cancelToken,
    ),
    ChatMessageDto.fromJson,
  );

  /// 거절하고 REJECTED 시스템 메시지를 돌려준다.
  Future<ChatMessageDto> reject(int roomId) => _call(
    () => _dio.post<Map<String, dynamic>>(
      '$_rooms/$roomId/reject',
      cancelToken: _cancelToken,
    ),
    ChatMessageDto.fromJson,
  );

  /// 채팅방을 신고한다. [detail]은 기타(`ETC`) 사유의 내용이다. 응답의 신고 ID는 쓰지 않는다.
  Future<void> report(int roomId, {required String reason, String? detail}) =>
      _send(
        () => _dio.post<Map<String, dynamic>>(
          '$_rooms/$roomId/reports',
          data: {'reason': reason, 'detail': ?detail},
          cancelToken: _cancelToken,
        ),
        (_) {},
      );

  /// 문의방의 상대 대표자를 차단한다. 이 방은 내 메시지함에서 사라진다.
  Future<void> block(int roomId) => _send(
    () => _dio.post<Map<String, dynamic>>(
      '$_rooms/$roomId/block',
      cancelToken: _cancelToken,
    ),
    (_) {},
  );

  /// 이 방의 새 메시지 알림을 끄거나([muted] true) 켠다. 사람마다 따로 저장된다.
  Future<void> setNotification(int roomId, {required bool muted}) => _send(
    () => _dio.patch<Map<String, dynamic>>(
      '$_rooms/$roomId/notification',
      data: {'muted': muted},
      cancelToken: _cancelToken,
    ),
    (_) {},
  );

  /// 방의 [lastReadMessageId]까지 읽었다고 알린다. 200 응답의 `data`는 쓰지 않는다:
  /// 새 안 읽은 수는 응답이 아니라 이후 메시지함·방 조회로 받는다.
  Future<void> markRead(int roomId, int lastReadMessageId) => _send(
    () => _dio.patch<Map<String, dynamic>>(
      '$_rooms/$roomId/read',
      data: {'lastReadMessageId': lastReadMessageId},
      cancelToken: _cancelToken,
    ),
    (_) {},
  );

  Future<T> _call<T>(
    Future<Response<Map<String, dynamic>>> Function() request,
    T Function(Map<String, dynamic> data) fromData,
  ) => _send(request, (data) => fromData(data! as Map<String, dynamic>));

  Future<T> _send<T>(
    Future<Response<Map<String, dynamic>>> Function() request,
    T Function(Object? data) fromData,
  ) async {
    try {
      final response = await request();
      return ApiResponse.fromJson(response.data!, fromData).data;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}
