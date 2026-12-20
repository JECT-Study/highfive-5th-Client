import '../../../../core/error/app_exception.dart';
import '../../models/chat_room.dart';
import '../../models/chat_report_reason.dart';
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
    'CHAT_006' => ChatFailure.inquiryBusy,
    'CHAT_007' => ChatFailure.invalidReadPosition,
    'CHAT_008' => ChatFailure.notAnswerable,
    'CHAT_009' => ChatFailure.concertNotEnded,
    'CHAT_010' || 'CHAT_011' => ChatFailure.notBlockable,
    'CHAT_012' => ChatFailure.blockedByMe,
    'CHAT_013' => ChatFailure.blockedByCounterpart,
    'CHAT_014' => ChatFailure.counterpartLeft,
    'MODERATION_001' => ChatFailure.forbiddenWord,
    'REPORT_001' => ChatFailure.reportDetailRequired,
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

ChatRoomKind chatRoomKindOf(String type) => switch (type) {
  'CONCERT' => ChatRoomKind.performance,
  'INQUIRY' => ChatRoomKind.inquiry,
  _ => throw FormatException('지원하지 않는 채팅방 종류', type),
};

bool chatCanLeave(String type, bool? canLeave) => canLeave ?? type == 'INQUIRY';

/// 신고 사유의 서버 값 (`ReportCreateRequest.reason`).
String chatReportReasonCode(ChatReportReason reason) => switch (reason) {
  ChatReportReason.spamAd => 'SPAM_AD',
  ChatReportReason.abuseHarassment => 'ABUSE_HARASSMENT',
  ChatReportReason.obsceneViolent => 'OBSCENE_VIOLENT',
  ChatReportReason.impersonation => 'IMPERSONATION',
  ChatReportReason.etc => 'ETC',
};

/// 식별할 수 없는 대상은 차단 메뉴에서 제외한다. 이름만 빠진 유효한 대상은 일반 이름을 쓴다.
ChatBlockTarget? chatBlockTargetOf(ChatBlockTargetDto? dto) {
  if (dto == null) return null;
  final target = ChatBlockTarget(
    bandName: dto.bandName ?? '상대 밴드',
    nickname: dto.nickname ?? '대표자',
    userId: dto.userId,
    bandId: dto.bandId,
  );
  return target.hasValidIdentity ? target : null;
}

InquiryTeam _team(ChatBandDto band) =>
    InquiryTeam(id: '${band.bandId}', name: band.name ?? '이름을 알 수 없는 밴드');

List<InquiryTeam> chatTeamsOf(ChatRoomDetailDto dto) {
  final bands = dto.participantBands;
  if (bands.isNotEmpty || dto.type == 'CONCERT') {
    return bands.map(_team).toList(growable: false);
  }
  // participantBands가 없던 이전 문의방 응답도 두 팀의 프로필을 제공한다.
  return [
    for (final band in [dto.targetBand, dto.inquirerBand].nonNulls) _team(band),
  ];
}

/// 서버 SYSTEM 메시지에는 문구가 없다. `systemType`으로 앱이 만든다.
/// [inquirerName]을 모르는 메시지함에서는 밴드 이름 없는 문구를 쓴다.
String _systemText(
  String? systemType, {
  String? inquirerName,
  String? subjectNickname,
  String? subjectTeam,
}) {
  switch (systemType) {
    case 'ACCEPTED':
      return inquirerName == null
          ? '합동 공연에 합류했어요.'
          : '$inquirerName 밴드가 합동 공연에 합류했어요.';
    case 'REJECTED':
      return '이번 공연은 함께하지 못하게 됐어요.';
    case 'LEADER_CHANGED':
      final leader = subjectTeam == null ? '대표자' : '$subjectTeam 대표자';
      return subjectNickname == null || subjectNickname.isEmpty
          ? '$leader가 변경되었어요.'
          : '$leader가 $subjectNickname님으로 변경되었어요.';
    default:
      return '채팅방에 새 알림이 있어요.';
  }
}

ChatMessage chatMessageOf(
  ChatMessageDto dto, {
  String? inquirerName,
  List<InquiryTeam> concertTeams = const [],
}) {
  final systemType = dto.type == 'SYSTEM' ? dto.systemType : null;
  final kind = switch ((dto.type, systemType)) {
    ('TEXT', _) => ChatMessageKind.text,
    ('SYSTEM', 'ACCEPTED') => ChatMessageKind.invitation,
    ('SYSTEM', 'REJECTED') => ChatMessageKind.rejection,
    ('SYSTEM', 'LEADER_CHANGED') => ChatMessageKind.handover,
    _ => ChatMessageKind.system,
  };
  final senderTeamIds = [for (final band in dto.senderBands) '${band.bandId}'];
  return ChatMessage(
    id: '${dto.messageId}',
    authorId: dto.senderUserId == null ? '' : '${dto.senderUserId}',
    authorName: dto.senderNickname ?? '',
    teamId:
        senderTeamIds.firstOrNull ??
        (dto.senderBandId == null ? '' : '${dto.senderBandId}'),
    senderTeamIds: senderTeamIds,
    text: kind == ChatMessageKind.text
        ? dto.content ?? ''
        : _systemText(
            systemType,
            inquirerName: inquirerName,
            subjectNickname: dto.subjectNickname,
            subjectTeam: concertTeams
                .where((team) => team.id == dto.subjectBandId?.toString())
                .firstOrNull
                ?.name,
          ),
    sentAt: dto.createdAt,
    kind: kind,
  );
}

/// 방 상세의 공고·공연·양쪽 밴드. 서버는 날짜·지역 같은 공고 정보를 주지 않아 [InquiryTarget.details]는 비어 있다.
InquiryTarget inquiryTargetOf(ChatRoomDetailDto dto) {
  // 공연방에는 문의의 두 당사자가 없다. 라인업 첫 팀을 주최자로 간주하지 않는다.
  const noInquiryTeam = InquiryTeam(id: '', name: '');
  final concert = chatRoomKindOf(dto.type) == ChatRoomKind.performance;
  final target = dto.targetBand;
  final inquirer = dto.inquirerBand;
  if (!concert && (target == null || inquirer == null)) {
    throw const FormatException('문의방에 참여 밴드 정보가 없습니다.');
  }
  return InquiryTarget(
    postId: dto.recruitPostId?.toString() ?? '',
    concertId: dto.concertId?.toString() ?? '',
    title: concert && dto.concertTitle.isEmpty ? '공연 채팅' : dto.concertTitle,
    details: const [],
    host: target == null ? noInquiryTeam : _team(target),
    applicant: inquirer == null ? noInquiryTeam : _team(inquirer),
  );
}

ChatRoomSummary chatRoomSummaryOf(ChatRoomSummaryDto dto) {
  final kind = chatRoomKindOf(dto.type);
  final concert = kind == ChatRoomKind.performance;
  final counterpart = dto.counterpartBand;
  if (!concert && counterpart == null) {
    throw const FormatException('문의방에 상대 밴드가 없습니다.');
  }
  return ChatRoomSummary(
    id: '${dto.chatRoomId}',
    kind: kind,
    name: concert
        ? (dto.concertTitle.isEmpty ? '공연 채팅' : dto.concertTitle)
        : _team(counterpart!).name,
    subtitle: concert
        ? '공연 채팅'
        : dto.inquiryStatus == null
        ? '밴드 프로필 문의'
        : dto.concertTitle,
    direction: concert
        ? null
        : switch (dto.direction) {
            'RECEIVED' => ChatInquiryDirection.received,
            'SENT' => ChatInquiryDirection.sent,
            _ => throw FormatException('문의 방향이 올바르지 않습니다.', dto.direction),
          },
    lastMessage: switch (dto.lastMessage) {
      null => null,
      final last when last.type == 'SYSTEM' => _systemText(last.systemType),
      final last => last.content ?? '',
    },
    lastActivityAt: dto.lastActivityAt,
    decision: concert ? null : inquiryDecisionOf(dto.inquiryStatus),
    unreadCount: dto.unreadCount,
    canLeave: chatCanLeave(dto.type, dto.canLeave),
    muted: dto.muted ?? false,
  );
}
