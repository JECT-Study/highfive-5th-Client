import 'package:json_annotation/json_annotation.dart';

part 'chat_dto.g.dart';

/// 채팅 API 응답의 `data` (docs/api/chat.md, Swagger 태그 채팅).
/// Swagger가 필수로 표시하지 않은 값 중 비어 올 수 있는 것은 null을 받는다.

/// 개수·커서처럼 0 이상 정수여야 하는 값. 없거나 null이면 null(모름)이다.
/// 값이 있는데 음수·소수·유한하지 않은 수·숫자 아님이면 모르는 것으로 넘기지 않고
/// [FormatException]을 던져 다른 필드의 파싱 오류와 같은 경로로 실패시킨다.
/// JSON이 정수로 보낸 `3.0`처럼 값이 정수인 실수는 정수로 받는다.
int? _nonNegativeInt(Object? value) => switch (value) {
  null => null,
  final int number when number >= 0 => number,
  final double number
      when number.isFinite &&
          number >= 0 &&
          number == number.truncateToDouble() =>
    number.toInt(),
  _ => throw FormatException('0 이상의 정수여야 합니다: ${value.runtimeType}', value),
};

/// 밴드 (`BandResponse`).
@JsonSerializable(createToJson: false)
class ChatBandDto {
  const ChatBandDto({required this.bandId, this.name, this.profileImageUrl});

  factory ChatBandDto.fromJson(Map<String, dynamic> json) =>
      _$ChatBandDtoFromJson(json);

  final int bandId;
  final String? name;

  /// 채팅 화면은 아직 밴드 이미지를 그리지 않는다.
  final String? profileImageUrl;
}

/// 메시지 (`ChatMessageResponse`). 메시지 조회 항목, 보내기·수락·거절 응답,
/// WebSocket으로 받는 메시지가 모두 이 형식이다.
@JsonSerializable(createToJson: false)
class ChatMessageDto {
  const ChatMessageDto({
    required this.messageId,
    required this.chatRoomId,
    required this.type,
    required this.createdAt,
    this.systemType,
    this.senderUserId,
    this.senderBandId,
    this.senderBands = const [],
    this.senderNickname,
    this.senderProfileImageUrl,
    this.subjectUserId,
    this.subjectBandId,
    this.subjectNickname,
    this.content,
  });

  factory ChatMessageDto.fromJson(Map<String, dynamic> json) =>
      _$ChatMessageDtoFromJson(json);

  final int messageId;
  final int chatRoomId;

  /// `TEXT` | `SYSTEM`.
  final String type;

  /// `SYSTEM`일 때 수락·거절·대표자 변경 등의 사건을 구분한다.
  final String? systemType;

  /// `SYSTEM`이면 null.
  final int? senderUserId;

  /// 호환용 (보낸 팀 중 첫 번째). [senderBands]가 비어 온 이전 응답에서만 쓴다.
  final int? senderBandId;

  /// 보낸 대표자의 팀. 두 팀 모두의 대표자면 두 팀이 온다. `SYSTEM`이면 비어 있다.
  final List<ChatBandDto> senderBands;
  final String? senderNickname;

  /// 채팅 화면은 아직 보낸 사람 이미지를 그리지 않는다.
  final String? senderProfileImageUrl;

  /// 대표자 변경의 대상. 시스템 메시지 작성자와 구분한다.
  final int? subjectUserId;
  final int? subjectBandId;
  final String? subjectNickname;

  /// `SYSTEM`이면 null.
  final String? content;

  /// 명세 없음: 서버 시각에 시간대 오프셋이 없다 (예: `2026-11-29T14:00:00`).
  /// 기기 현지 시각으로 읽는다.
  final DateTime createdAt;
}

/// 메시지 목록 (`ChatMessageListResponse`). 최신순이다.
@JsonSerializable(createToJson: false)
class ChatMessagePageDto {
  const ChatMessagePageDto({
    required this.messages,
    required this.hasNext,
    this.nextCursor,
  });

  factory ChatMessagePageDto.fromJson(Map<String, dynamic> json) =>
      _$ChatMessagePageDtoFromJson(json);

  final List<ChatMessageDto> messages;
  final bool hasNext;

  /// 이전 메시지를 더 불러올 때 `before`로 보낼 값. 없으면 null.
  final int? nextCursor;
}

/// 채팅방 상세 (`ChatRoomDetailResponse`).
@JsonSerializable(createToJson: false)
class ChatRoomDetailDto {
  const ChatRoomDetailDto({
    required this.chatRoomId,
    this.type = 'INQUIRY',
    required this.inquiryStatus,
    this.targetBand,
    this.inquirerBand,
    this.participantBands = const [],
    required this.myBandIds,
    required this.canWrite,
    required this.canAnswer,
    this.canLeave,
    this.recruitPostId,
    this.concertId,
    this.concertTitle = '',
    this.myLastReadMessageId,
    this.blockTarget,
    this.muted,
    this.counterpartLeft,
  });

  factory ChatRoomDetailDto.fromJson(Map<String, dynamic> json) =>
      _$ChatRoomDetailDtoFromJson(json);

  final int chatRoomId;
  final String type;

  /// 공고 문의는 `PENDING` | `ACCEPTED` | `REJECTED`, 밴드 프로필 문의는 null.
  final String? inquiryStatus;
  final int? recruitPostId;
  final int? concertId;
  final String concertTitle;

  /// 공고를 올린 밴드.
  final ChatBandDto? targetBand;

  /// 문의한 밴드.
  final ChatBandDto? inquirerBand;

  /// 공연 채팅은 라인업 순서다. 밴드 간 주최·문의 역할은 제공하지 않는다.
  final List<ChatBandDto> participantBands;

  /// 이 방에 참여하는 밴드 중 내가 속한 밴드.
  final List<int> myBandIds;

  /// false면 입력창 대신 "대표자만 메시지를 보낼 수 있어요" 안내.
  final bool canWrite;

  /// 수락·거절 버튼을 보여 줄지.
  final bool canAnswer;

  /// 예전 문의 응답에는 없었다. 공연 채팅은 서버가 허용할 때만 나갈 수 있다.
  final bool? canLeave;

  /// 내가 마지막으로 읽은 메시지 ID. 값이 없으면 null이다.
  @JsonKey(fromJson: _nonNegativeInt)
  final int? myLastReadMessageId;

  /// 차단하기 대상. 공연 채팅방 등 차단할 수 없으면 null.
  final ChatBlockTargetDto? blockTarget;

  /// 내가 이 방의 알림을 껐는지. 이전 응답처럼 없으면 켜진 것으로 본다.
  final bool? muted;

  /// 문의방에서 상대가 나갔는지. 공연 채팅방은 늘 false이고, 없으면 나가지 않은 것으로 본다.
  final bool? counterpartLeft;
}

/// 차단하기 대상 (`BlockTargetResponse`). 상대 밴드의 지금 대표자.
@JsonSerializable(createToJson: false)
class ChatBlockTargetDto {
  const ChatBlockTargetDto({
    this.bandName,
    this.nickname,
    this.userId,
    this.bandId,
  });

  factory ChatBlockTargetDto.fromJson(Map<String, dynamic> json) =>
      _$ChatBlockTargetDtoFromJson(json);

  final String? bandName;
  final String? nickname;

  @JsonKey(fromJson: _identity)
  final int? userId;
  @JsonKey(fromJson: _identity)
  final int? bandId;

  // 차단은 현재 대표자를 대상으로 하므로 불명확한 ID로 확인을 이어가지 않는다.
  static int? _identity(Object? value) => switch (value) {
    final int id when id > 0 => id,
    _ => null,
  };
}

/// 메시지함 항목의 마지막 메시지 (`LastMessage`).
@JsonSerializable(createToJson: false)
class ChatLastMessageDto {
  const ChatLastMessageDto({required this.type, this.systemType, this.content});

  factory ChatLastMessageDto.fromJson(Map<String, dynamic> json) =>
      _$ChatLastMessageDtoFromJson(json);

  final String type;
  final String? systemType;
  final String? content;
}

/// 메시지함 항목 (`ChatRoomSummaryResponse`).
@JsonSerializable(createToJson: false)
class ChatRoomSummaryDto {
  const ChatRoomSummaryDto({
    required this.chatRoomId,
    this.type = 'INQUIRY',
    this.direction,
    required this.inquiryStatus,
    this.counterpartBand,
    required this.lastActivityAt,
    this.concertTitle = '',
    this.lastMessage,
    this.unreadCount,
    this.canLeave,
    this.muted,
  });

  factory ChatRoomSummaryDto.fromJson(Map<String, dynamic> json) =>
      _$ChatRoomSummaryDtoFromJson(json);

  final int chatRoomId;
  final String type;

  /// `RECEIVED` 받은 문의 | `SENT` 보낸 문의.
  final String? direction;

  /// 공고와 연결되지 않은 밴드 프로필 문의는 null.
  final String? inquiryStatus;
  final String concertTitle;

  /// 상대 밴드.
  final ChatBandDto? counterpartBand;

  /// 아직 메시지가 없으면 null.
  final ChatLastMessageDto? lastMessage;

  /// 정렬 기준 시각 (마지막 메시지, 없으면 방을 만든 시각).
  final DateTime lastActivityAt;
  final bool? canLeave;

  /// 안 읽은 메시지 수. 값이 없으면 null(모름)이고 잘못된 형식은 파싱 오류다.
  @JsonKey(fromJson: _nonNegativeInt)
  final int? unreadCount;

  /// 내가 이 방의 알림을 껐는지. 없으면 켜진 것으로 본다.
  final bool? muted;
}

/// 메시지함 한 쪽 (`PageResponseChatRoomSummaryResponse`).
@JsonSerializable(createToJson: false)
class ChatRoomPageDto {
  const ChatRoomPageDto({required this.content, required this.hasNext});

  factory ChatRoomPageDto.fromJson(Map<String, dynamic> json) =>
      _$ChatRoomPageDtoFromJson(json);

  final List<ChatRoomSummaryDto> content;
  final bool hasNext;
}

/// 문의하기 응답 (`InquiryCreateResponse`). 새 방(201)·기존 방(200) 모두 같은 모양이다.
@JsonSerializable(createToJson: false)
class InquiryCreatedDto {
  const InquiryCreatedDto({required this.chatRoomId});

  factory InquiryCreatedDto.fromJson(Map<String, dynamic> json) =>
      _$InquiryCreatedDtoFromJson(json);

  @JsonKey(fromJson: _roomId)
  final int chatRoomId;

  static int _roomId(Object? value) => switch (value) {
    final int id when id > 0 => id,
    _ => throw const FormatException('문의 응답의 방 ID가 유효하지 않습니다.'),
  };
}
