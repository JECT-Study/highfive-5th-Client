// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'band_join_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Map<String, dynamic> _$BandJoinRequestDtoToJson(BandJoinRequestDto instance) =>
    <String, dynamic>{'inviteCode': instance.inviteCode};

BandJoinResponseDto _$BandJoinResponseDtoFromJson(Map<String, dynamic> json) =>
    BandJoinResponseDto(
      bandId: (json['bandId'] as num).toInt(),
      name: json['name'] as String,
    );
