// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'recruit_post_list_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RecruitPostListDto _$RecruitPostListDtoFromJson(Map<String, dynamic> json) =>
    RecruitPostListDto(
      content: (json['content'] as List<dynamic>)
          .map((e) => RecruitPostSummaryDto.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasNext: json['hasNext'] as bool,
      totalElements: (json['totalElements'] as num?)?.toInt() ?? 0,
    );

RecruitPostSummaryDto _$RecruitPostSummaryDtoFromJson(
  Map<String, dynamic> json,
) => RecruitPostSummaryDto(
  recruitPostId: (json['recruitPostId'] as num).toInt(),
  title: json['title'] as String,
  posterImageUrl: json['posterImageUrl'] as String?,
  genres:
      (json['genres'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const [],
  region: json['region'] as String?,
  performDate: json['performDate'] as String?,
  status: json['status'] as String,
  deadline: json['deadline'] as String?,
  wantedCareerLevel: json['wantedCareerLevel'] as String?,
  joinedTeamCount: (json['joinedTeamCount'] as num?)?.toInt() ?? 0,
  recruitTeamCount: (json['recruitTeamCount'] as num?)?.toInt() ?? 0,
  isFavorite: json['isFavorite'] as bool? ?? false,
);
