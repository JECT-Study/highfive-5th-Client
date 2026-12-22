// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notification_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

NotificationPageDto _$NotificationPageDtoFromJson(Map<String, dynamic> json) =>
    NotificationPageDto(
      content:
          (json['content'] as List<dynamic>?)
              ?.map((e) => NotificationDto.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      hasNext: json['hasNext'] as bool? ?? false,
    );

NotificationDto _$NotificationDtoFromJson(Map<String, dynamic> json) =>
    NotificationDto(
      id: (json['id'] as num).toInt(),
      category: $enumDecode(
        _$NotificationCategoryDtoEnumMap,
        json['category'],
        unknownValue: NotificationCategoryDto.unknown,
      ),
      title: json['title'] as String,
      isRead: json['isRead'] as bool,
      createdAt: seoulDateTime(json['createdAt'] as String),
      type: json['type'] as String?,
      body: json['body'] as String?,
      targetType: $enumDecodeNullable(
        _$NotificationTargetTypeDtoEnumMap,
        json['targetType'],
        unknownValue: JsonKey.nullForUndefinedEnumValue,
      ),
      targetId: (json['targetId'] as num?)?.toInt(),
    );

const _$NotificationCategoryDtoEnumMap = {
  NotificationCategoryDto.inquiry: 'INQUIRY',
  NotificationCategoryDto.concertNews: 'CONCERT_NEWS',
  NotificationCategoryDto.ticket: 'TICKET',
  NotificationCategoryDto.role: 'ROLE',
  NotificationCategoryDto.unknown: 'unknown',
};

const _$NotificationTargetTypeDtoEnumMap = {
  NotificationTargetTypeDto.band: 'BAND',
  NotificationTargetTypeDto.chatRoom: 'CHAT_ROOM',
  NotificationTargetTypeDto.concert: 'CONCERT',
  NotificationTargetTypeDto.ticketApplication: 'TICKET_APPLICATION',
};
