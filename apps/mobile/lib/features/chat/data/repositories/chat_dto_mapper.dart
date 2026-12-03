import '../../../../core/error/app_exception.dart';
import '../../models/chat_room.dart';
import '../../models/chat_room_summary.dart';
import '../../models/inquiry_decision.dart';
import '../dto/chat_dto.dart';

/// 서버 오류를 화면이 안내할 상태로 바꾼다 (docs/api/chat.md 에러 코드).
/// 표에 없는 오류는 null: 원래 오류를 그대로 던져 일반 안내와 다시 시도를 보인다.
ChatFailure? chatFailureOf(AppException error) => switch (error) {
  NetworkException() => ChatFailure.offline,
  ApiException(:final code) => switch (code) {
    'CHAT_001' => ChatFailure.roomMissing,
    'CHAT_002' => ChatFailure.ownPost,
    'CHAT_003' => ChatFailure.decisionConflict,
    'CHAT_004' => ChatFailure.postClosed,
    'CHAT_005' => ChatFailure.senderBandRequired,
    'CHAT_006' => ChatFailure.inquiryBusy,
    'BAND_004' => ChatFailure.bandMissing,
    'RECRUIT_001' => ChatFailure.postMissing,
    'CONCERT_001' => ChatFailure.concertMissing,
    'COMMON_004' => ChatFailure.invalidInput,
    'AUTH_005' => ChatFailure.forbidden,
    // AUTH_002는 인터셉터가 재발급하고 다시 보낸다. 여기까지 오면 재발급을 못 한 것이라 다시 시도하게 둔다.
    'AUTH_001' || 'AUTH_003' || 'AUTH_004' => ChatFailure.sessionEnded,
    _ => null,
  },
  UnknownApiException() => null,
};

InquiryDecision? inquiryDecisionOf(String? status) => switch (status) {
  null => null,
  'ACCEPTED' => InquiryDecision.accepted,
  'REJECTED' => InquiryDecision.rejected,
  _ => InquiryDecision.pending,
};

InquiryTeam _team(ChatBandDto band) =>
    InquiryTeam(id: '${band.bandId}', name: band.name);

/// 서버 SYSTEM 메시지에는 문구가 없다. `systemType`으로 앱이 만든다.
/// [inquirerName]을 모르는 메시지함에서는 밴드 이름 없는 문구를 쓴다.
String _systemText(String? systemType, {String? inquirerName}) =>
    switch (systemType) {
      'ACCEPTED' =>
        inquirerName == null
            ? '합동 공연에 합류했어요.'
            : '$inquirerName 밴드가 합동 공연에 합류했어요.',
      'REJECTED' => '이번 공연은 함께하지 못하게 됐어요.',
      _ => '',
    };

ChatMessage chatMessageOf(ChatMessageDto dto, {required String inquirerName}) {
  final system = dto.type == 'SYSTEM';
  return ChatMessage(
    id: '${dto.messageId}',
    authorId: dto.senderUserId == null ? '' : '${dto.senderUserId}',
    authorName: dto.senderNickname ?? '',
    teamId: dto.senderBandId == null ? '' : '${dto.senderBandId}',
    text: system
        ? _systemText(dto.systemType, inquirerName: inquirerName)
        : dto.content ?? '',
    sentAt: dto.createdAt,
    kind: switch ((system, dto.systemType)) {
      (true, 'REJECTED') => ChatMessageKind.rejection,
      (true, _) => ChatMessageKind.invitation,
      (false, _) => ChatMessageKind.text,
    },
  );
}

/// 방 상세의 공고·공연·양쪽 밴드. 서버는 날짜·지역 같은 공고 정보를 주지 않아 [InquiryTarget.details]는 비어 있다.
InquiryTarget inquiryTargetOf(ChatRoomDetailDto dto) => InquiryTarget(
  postId: dto.recruitPostId == null ? '' : '${dto.recruitPostId}',
  concertId: dto.concertId == null ? '' : '${dto.concertId}',
  title: dto.concertTitle,
  details: const [],
  host: _team(dto.targetBand),
  applicant: _team(dto.inquirerBand),
);

ChatRoomSummary chatRoomSummaryOf(ChatRoomSummaryDto dto) => ChatRoomSummary(
  id: '${dto.chatRoomId}',
  kind: ChatRoomKind.inquiry,
  name: dto.counterpartBand.name,
  subtitle: dto.inquiryStatus == null ? '밴드 프로필 문의' : dto.concertTitle,
  direction: dto.direction == 'RECEIVED'
      ? ChatInquiryDirection.received
      : ChatInquiryDirection.sent,
  lastMessage: switch (dto.lastMessage) {
    null => null,
    final last when last.type == 'SYSTEM' => _systemText(last.systemType),
    final last => last.content ?? '',
  },
  lastActivityAt: dto.lastActivityAt,
  decision: inquiryDecisionOf(dto.inquiryStatus),
  unreadCount: dto.unreadCount,
);
