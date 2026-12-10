// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'recruit_band_list_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RecruitBandListDto _$RecruitBandListDtoFromJson(Map<String, dynamic> json) =>
    RecruitBandListDto(
      content: (json['content'] as List<dynamic>)
          .map((e) => RecruitBandSummaryDto.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasNext: json['hasNext'] as bool,
      totalElements: (json['totalElements'] as num?)?.toInt() ?? 0,
    );

RecruitBandSummaryDto _$RecruitBandSummaryDtoFromJson(
  Map<String, dynamic> json,
) => RecruitBandSummaryDto(
  bandId: (json['bandId'] as num).toInt(),
  name: json['name'] as String,
  profileImageUrl: json['profileImageUrl'] as String?,
  genres:
      (json['genres'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const [],
  careerLevel: json['careerLevel'] as String?,
  region: json['region'] as String?,
  memberCount: (json['memberCount'] as num?)?.toInt() ?? 0,
);
