// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'band_create_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Map<String, dynamic> _$BandCreateRequestDtoToJson(
  BandCreateRequestDto instance,
) => <String, dynamic>{
  'name': instance.name,
  'genreCodes': instance.genreCodes,
  'genreCustomName': instance.genreCustomName,
  'positionCodes': instance.positionCodes,
  'positionCustomName': instance.positionCustomName,
  'careerLevel': instance.careerLevel,
  'memberCount': instance.memberCount,
  'regionCode': instance.regionCode,
  'districtCodes': instance.districtCodes,
  'introduction': instance.introduction,
  'profileImageUrl': instance.profileImageUrl,
};

BandCreateResponseDto _$BandCreateResponseDtoFromJson(
  Map<String, dynamic> json,
) => BandCreateResponseDto(
  bandId: (json['bandId'] as num).toInt(),
  name: json['name'] as String,
  inviteCode: json['inviteCode'] as String,
);
