// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'my_info_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MyInfoDto _$MyInfoDtoFromJson(Map<String, dynamic> json) => MyInfoDto(
  nickname: json['nickname'] as String?,
  profileImageUrl: json['profileImageUrl'] as String?,
  genreCodes: (json['genreCodes'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
  genreCustomName: json['genreCustomName'] as String?,
  positionCodes: (json['positionCodes'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
  positionCustomName: json['positionCustomName'] as String?,
);
