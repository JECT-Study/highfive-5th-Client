// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notification_settings_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

NotificationSettingsDto _$NotificationSettingsDtoFromJson(
  Map<String, dynamic> json,
) => NotificationSettingsDto(
  chatEnabled: json['chatEnabled'] as bool,
  inviteEnabled: json['inviteEnabled'] as bool,
  concertEnabled: json['concertEnabled'] as bool,
  ticketEnabled: json['ticketEnabled'] as bool,
);

Map<String, dynamic> _$NotificationSettingsDtoToJson(
  NotificationSettingsDto instance,
) => <String, dynamic>{
  'chatEnabled': instance.chatEnabled,
  'inviteEnabled': instance.inviteEnabled,
  'concertEnabled': instance.concertEnabled,
  'ticketEnabled': instance.ticketEnabled,
};
