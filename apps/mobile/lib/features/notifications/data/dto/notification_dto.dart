import 'package:json_annotation/json_annotation.dart';

import '../../models/app_notification.dart';

part 'notification_dto.g.dart';

/// `GET /api/v1/notifications`의 `data` (최신순 페이지).
@JsonSerializable(createToJson: false)
class NotificationPageDto {
  const NotificationPageDto({this.content = const [], this.hasNext = false});

  factory NotificationPageDto.fromJson(Map<String, dynamic> json) =>
      _$NotificationPageDtoFromJson(json);

  final List<NotificationDto> content;
  final bool hasNext;

  NotificationPage toModel() =>
      (items: [for (final item in content) item.toModel()], hasNext: hasNext);
}

/// 알림 하나. 제목은 서버 `title`이고, `type`은 공연에서 열 탭을 고를 때만 쓴다.
@JsonSerializable(createToJson: false)
class NotificationDto {
  const NotificationDto({
    required this.id,
    required this.category,
    required this.title,
    required this.isRead,
    required this.createdAt,
    this.type,
    this.body,
    this.targetType,
    this.targetId,
  });

  factory NotificationDto.fromJson(Map<String, dynamic> json) =>
      _$NotificationDtoFromJson(json);

  final int id;

  @JsonKey(unknownEnumValue: NotificationCategoryDto.unknown)
  final NotificationCategoryDto category;
  final String title;

  /// 알림 종류 (예: `NOTICE_POSTED`). 모르는 종류도 그대로 받는다.
  final String? type;

  /// 본문 요약. 없으면 null.
  final String? body;

  /// 누르면 열 대상 종류. 없거나 앱이 모르는 종류면 null.
  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final NotificationTargetTypeDto? targetType;
  final int? targetId;
  final bool isRead;

  /// 서울 시간이고 시간대 표기가 없다. UTC로 바꿔 두고 화면이 기기 시간대로 보인다.
  @JsonKey(fromJson: seoulDateTime)
  final DateTime createdAt;

  AppNotification toModel() => AppNotification(
    id: id,
    category: switch (category) {
      NotificationCategoryDto.inquiry => NotificationCategory.inquiry,
      NotificationCategoryDto.concertNews => NotificationCategory.concert,
      NotificationCategoryDto.ticket => NotificationCategory.ticket,
      NotificationCategoryDto.role => NotificationCategory.role,
      NotificationCategoryDto.unknown => NotificationCategory.other,
    },
    title: title,
    message: body ?? '',
    receivedAt: createdAt,
    // 종류와 ID가 모두 있을 때만 연다.
    target: switch ((targetType, targetId)) {
      (final target?, final id?) => (type: target.toModel(type), id: id),
      _ => null,
    },
    read: isRead,
  );
}

enum NotificationCategoryDto {
  @JsonValue('INQUIRY')
  inquiry,
  @JsonValue('CONCERT_NEWS')
  concertNews,
  @JsonValue('TICKET')
  ticket,
  @JsonValue('ROLE')
  role,
  unknown,
}

enum NotificationTargetTypeDto {
  @JsonValue('BAND')
  band,
  @JsonValue('CHAT_ROOM')
  chatRoom,
  @JsonValue('CONCERT')
  concert,
  @JsonValue('TICKET_APPLICATION')
  ticketApplication;

  /// 공연은 [notificationType]에 맞는 탭을 고른다. 탭을 정하지 않은 종류는 정보 탭이다.
  NotificationTargetType toModel(String? notificationType) => switch (this) {
    band => NotificationTargetType.band,
    chatRoom => NotificationTargetType.chatRoom,
    concert => switch (notificationType) {
      'NOTICE_POSTED' || 'COMMENT_POSTED' => NotificationTargetType.concertFeed,
      'SCHEDULE_CREATED' => NotificationTargetType.concertSchedule,
      'ACCOUNT_OWNER_ASSIGNED' ||
      'NOTIFY_APPLICANTS_REMINDER' => NotificationTargetType.concertTickets,
      _ => NotificationTargetType.concert,
    },
    ticketApplication => NotificationTargetType.ticketApplication,
  };
}

/// 서버 시각(`2026-12-09T19:00:00`, 서울 시간)을 UTC로. 시간대가 붙어 오면 그대로 읽는다.
DateTime seoulDateTime(String value) =>
    DateTime.parse(_hasOffset.hasMatch(value) ? value : '$value+09:00');

final _hasOffset = RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false);
