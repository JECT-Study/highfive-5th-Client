// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ChatBandDto _$ChatBandDtoFromJson(Map<String, dynamic> json) => ChatBandDto(
  bandId: (json['bandId'] as num).toInt(),
  name: json['name'] as String?,
  profileImageUrl: json['profileImageUrl'] as String?,
);

ChatMessageDto _$ChatMessageDtoFromJson(Map<String, dynamic> json) =>
    ChatMessageDto(
      messageId: (json['messageId'] as num).toInt(),
      chatRoomId: (json['chatRoomId'] as num).toInt(),
      type: json['type'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      systemType: json['systemType'] as String?,
      senderUserId: (json['senderUserId'] as num?)?.toInt(),
      senderBandId: (json['senderBandId'] as num?)?.toInt(),
      senderBands:
          (json['senderBands'] as List<dynamic>?)
              ?.map((e) => ChatBandDto.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      senderNickname: json['senderNickname'] as String?,
      senderProfileImageUrl: json['senderProfileImageUrl'] as String?,
      subjectUserId: (json['subjectUserId'] as num?)?.toInt(),
      subjectBandId: (json['subjectBandId'] as num?)?.toInt(),
      subjectNickname: json['subjectNickname'] as String?,
      content: json['content'] as String?,
    );

ChatMessagePageDto _$ChatMessagePageDtoFromJson(Map<String, dynamic> json) =>
    ChatMessagePageDto(
      messages: (json['messages'] as List<dynamic>)
          .map((e) => ChatMessageDto.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasNext: json['hasNext'] as bool,
      nextCursor: (json['nextCursor'] as num?)?.toInt(),
    );

ChatRoomDetailDto _$ChatRoomDetailDtoFromJson(Map<String, dynamic> json) =>
    ChatRoomDetailDto(
      chatRoomId: (json['chatRoomId'] as num).toInt(),
      type: json['type'] as String? ?? 'INQUIRY',
      inquiryStatus: json['inquiryStatus'] as String?,
      targetBand: json['targetBand'] == null
          ? null
          : ChatBandDto.fromJson(json['targetBand'] as Map<String, dynamic>),
      inquirerBand: json['inquirerBand'] == null
          ? null
          : ChatBandDto.fromJson(json['inquirerBand'] as Map<String, dynamic>),
      participantBands:
          (json['participantBands'] as List<dynamic>?)
              ?.map((e) => ChatBandDto.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      myBandIds: (json['myBandIds'] as List<dynamic>)
          .map((e) => (e as num).toInt())
          .toList(),
      canWrite: json['canWrite'] as bool,
      canAnswer: json['canAnswer'] as bool,
      canLeave: json['canLeave'] as bool?,
      recruitPostId: (json['recruitPostId'] as num?)?.toInt(),
      concertId: (json['concertId'] as num?)?.toInt(),
      concertTitle: json['concertTitle'] as String? ?? '',
      myLastReadMessageId: _nonNegativeInt(json['myLastReadMessageId']),
      blockTarget: json['blockTarget'] == null
          ? null
          : ChatBlockTargetDto.fromJson(
              json['blockTarget'] as Map<String, dynamic>,
            ),
      muted: json['muted'] as bool?,
      counterpartLeft: json['counterpartLeft'] as bool?,
    );

ChatBlockTargetDto _$ChatBlockTargetDtoFromJson(Map<String, dynamic> json) =>
    ChatBlockTargetDto(
      bandName: json['bandName'] as String?,
      nickname: json['nickname'] as String?,
      userId: ChatBlockTargetDto._identity(json['userId']),
      bandId: ChatBlockTargetDto._identity(json['bandId']),
    );

ChatLastMessageDto _$ChatLastMessageDtoFromJson(Map<String, dynamic> json) =>
    ChatLastMessageDto(
      type: json['type'] as String,
      systemType: json['systemType'] as String?,
      content: json['content'] as String?,
    );

ChatRoomSummaryDto _$ChatRoomSummaryDtoFromJson(Map<String, dynamic> json) =>
    ChatRoomSummaryDto(
      chatRoomId: (json['chatRoomId'] as num).toInt(),
      type: json['type'] as String? ?? 'INQUIRY',
      direction: json['direction'] as String?,
      inquiryStatus: json['inquiryStatus'] as String?,
      counterpartBand: json['counterpartBand'] == null
          ? null
          : ChatBandDto.fromJson(
              json['counterpartBand'] as Map<String, dynamic>,
            ),
      lastActivityAt: DateTime.parse(json['lastActivityAt'] as String),
      concertTitle: json['concertTitle'] as String? ?? '',
      lastMessage: json['lastMessage'] == null
          ? null
          : ChatLastMessageDto.fromJson(
              json['lastMessage'] as Map<String, dynamic>,
            ),
      unreadCount: _nonNegativeInt(json['unreadCount']),
      canLeave: json['canLeave'] as bool?,
      muted: json['muted'] as bool?,
    );

ChatRoomPageDto _$ChatRoomPageDtoFromJson(Map<String, dynamic> json) =>
    ChatRoomPageDto(
      content: (json['content'] as List<dynamic>)
          .map((e) => ChatRoomSummaryDto.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasNext: json['hasNext'] as bool,
    );

InquiryCreatedDto _$InquiryCreatedDtoFromJson(Map<String, dynamic> json) =>
    InquiryCreatedDto(
      chatRoomId: InquiryCreatedDto._roomId(json['chatRoomId']),
    );
