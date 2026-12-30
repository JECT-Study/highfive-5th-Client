// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'schedule_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Map<String, dynamic> _$ScheduleWriteRequestDtoToJson(
  ScheduleWriteRequestDto instance,
) => <String, dynamic>{
  'title': instance.title,
  'kind': instance.kind,
  'date': instance.date,
  'visibility': instance.visibility,
  'bandIds': instance.bandIds,
  'startTime': instance.startTime,
  'endTime': instance.endTime,
  'place': instance.place,
  'description': instance.description,
};

ScheduleCreateResponseDto _$ScheduleCreateResponseDtoFromJson(
  Map<String, dynamic> json,
) => ScheduleCreateResponseDto(scheduleId: (json['scheduleId'] as num).toInt());

ScheduleMonthResponseDto _$ScheduleMonthResponseDtoFromJson(
  Map<String, dynamic> json,
) => ScheduleMonthResponseDto(
  schedules:
      (json['schedules'] as List<dynamic>?)
          ?.map((e) => ScheduleResponseDto.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

ScheduleResponseDto _$ScheduleResponseDtoFromJson(Map<String, dynamic> json) =>
    ScheduleResponseDto(
      scheduleId: (json['scheduleId'] as num).toInt(),
      title: json['title'] as String,
      kind: json['kind'] as String,
      date: json['date'] as String,
      visibility: json['visibility'] as String,
      startTime: json['startTime'] as String?,
      endTime: json['endTime'] as String?,
      place: json['place'] as String?,
      description: json['description'] as String?,
      bands:
          (json['bands'] as List<dynamic>?)
              ?.map((e) => ScheduleBandDto.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      author: json['author'] == null
          ? null
          : ScheduleAuthorDto.fromJson(json['author'] as Map<String, dynamic>),
      isMine: json['isMine'] as bool? ?? false,
    );

ScheduleBandDto _$ScheduleBandDtoFromJson(Map<String, dynamic> json) =>
    ScheduleBandDto(
      bandId: (json['bandId'] as num).toInt(),
      bandName: json['bandName'] as String,
    );

ScheduleAuthorDto _$ScheduleAuthorDtoFromJson(Map<String, dynamic> json) =>
    ScheduleAuthorDto(
      nickname: json['nickname'] as String?,
      profileImageUrl: json['profileImageUrl'] as String?,
    );
