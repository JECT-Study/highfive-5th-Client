// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'recruit_post_detail_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RecruitPostDetailDto _$RecruitPostDetailDtoFromJson(
  Map<String, dynamic> json,
) => RecruitPostDetailDto(
  recruitPostId: (json['recruitPostId'] as num).toInt(),
  status: json['status'] as String,
  deadline: json['deadline'] as String,
  wantedCareerLevel: json['wantedCareerLevel'] as String,
  teamTypes: (json['teamTypes'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
  description: json['description'] as String,
  concert: RecruitPostConcertDto.fromJson(
    json['concert'] as Map<String, dynamic>,
  ),
);

RecruitPostConcertDto _$RecruitPostConcertDtoFromJson(
  Map<String, dynamic> json,
) => RecruitPostConcertDto(
  concertId: (json['concertId'] as num).toInt(),
  performDate: json['performDate'] as String?,
);
