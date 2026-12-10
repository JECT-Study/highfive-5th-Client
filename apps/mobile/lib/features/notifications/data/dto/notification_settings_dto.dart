import 'package:json_annotation/json_annotation.dart';

import '../../models/notification_preferences.dart';

part 'notification_settings_dto.g.dart';

/// `GET|PUT /api/v1/users/me/notification-settings`의 본문과 `data`. 4개 모두 필수다.
@JsonSerializable()
class NotificationSettingsDto {
  const NotificationSettingsDto({
    required this.chatEnabled,
    required this.inviteEnabled,
    required this.concertEnabled,
    required this.ticketEnabled,
  });

  factory NotificationSettingsDto.fromJson(Map<String, dynamic> json) =>
      _$NotificationSettingsDtoFromJson(json);

  factory NotificationSettingsDto.fromModel(NotificationPreferences model) =>
      NotificationSettingsDto(
        chatEnabled: model.isOn(NotificationTopic.chat),
        inviteEnabled: model.isOn(NotificationTopic.invitation),
        concertEnabled: model.isOn(NotificationTopic.concert),
        ticketEnabled: model.isOn(NotificationTopic.payment),
      );

  final bool chatEnabled;
  final bool inviteEnabled;
  final bool concertEnabled;
  final bool ticketEnabled;

  Map<String, dynamic> toJson() => _$NotificationSettingsDtoToJson(this);

  NotificationPreferences toModel() => NotificationPreferences(
    topics: Map.unmodifiable({
      NotificationTopic.chat: chatEnabled,
      NotificationTopic.invitation: inviteEnabled,
      NotificationTopic.concert: concertEnabled,
      NotificationTopic.payment: ticketEnabled,
    }),
  );
}
