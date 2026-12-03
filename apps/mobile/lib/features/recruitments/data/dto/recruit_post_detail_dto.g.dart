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
  joinedTeamCount: (json['joinedTeamCount'] as num?)?.toInt() ?? 0,
  recruitTeamCount: (json['recruitTeamCount'] as num?)?.toInt() ?? 0,
  teams:
      (json['teams'] as List<dynamic>?)
          ?.map((e) => RecruitPostTeamDto.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  isFavorite: json['isFavorite'] as bool? ?? false,
  isMine: json['isMine'] as bool? ?? false,
  canInquire: json['canInquire'] as bool? ?? false,
);

RecruitPostConcertDto _$RecruitPostConcertDtoFromJson(
  Map<String, dynamic> json,
) => RecruitPostConcertDto(
  concertId: (json['concertId'] as num).toInt(),
  title: json['title'] as String? ?? '',
  genres:
      (json['genres'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      [],
  performDate: json['performDate'] as String?,
  startTime: json['startTime'] as String?,
  endTime: json['endTime'] as String?,
  place: json['place'] as String?,
  address: json['address'] as String?,
  region: json['region'] as String?,
  rentalFee: (json['rentalFee'] as num?)?.toInt(),
  posterImageUrl: json['posterImageUrl'] as String?,
);

RecruitPostTeamDto _$RecruitPostTeamDtoFromJson(Map<String, dynamic> json) =>
    RecruitPostTeamDto(
      isHost: json['isHost'] as bool? ?? false,
      band: RecruitPostBandDto.fromJson(json['band'] as Map<String, dynamic>),
    );

RecruitPostBandDto _$RecruitPostBandDtoFromJson(Map<String, dynamic> json) =>
    RecruitPostBandDto(
      bandId: (json['bandId'] as num).toInt(),
      name: json['name'] as String,
      profileImageUrl: json['profileImageUrl'] as String?,
    );
