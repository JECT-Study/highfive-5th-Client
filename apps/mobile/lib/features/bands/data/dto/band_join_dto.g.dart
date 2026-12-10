// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'band_join_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BandPreviewResponseDto _$BandPreviewResponseDtoFromJson(
  Map<String, dynamic> json,
) => BandPreviewResponseDto(
  bandId: (json['bandId'] as num).toInt(),
  name: json['name'] as String,
  profileImageUrl: json['profileImageUrl'] as String?,
  leaderNickname: json['leaderNickname'] as String?,
  genreCodes:
      (json['genreCodes'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      [],
  genreCustomName: json['genreCustomName'] as String?,
  careerLevel: json['careerLevel'] as String?,
  introduction: json['introduction'] as String? ?? '',
);

Map<String, dynamic> _$BandJoinRequestDtoToJson(BandJoinRequestDto instance) =>
    <String, dynamic>{'inviteCode': instance.inviteCode};

BandJoinResponseDto _$BandJoinResponseDtoFromJson(Map<String, dynamic> json) =>
    BandJoinResponseDto(
      bandId: (json['bandId'] as num).toInt(),
      name: json['name'] as String,
    );
