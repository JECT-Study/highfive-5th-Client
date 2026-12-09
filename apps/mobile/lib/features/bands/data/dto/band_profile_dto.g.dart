// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'band_profile_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BandProfileDto _$BandProfileDtoFromJson(
  Map<String, dynamic> json,
) => BandProfileDto(
  bandId: (json['bandId'] as num).toInt(),
  name: json['name'] as String,
  genreCodes:
      (json['genreCodes'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      [],
  genreCustomName: json['genreCustomName'] as String?,
  positionCodes:
      (json['positionCodes'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      [],
  positionCustomName: json['positionCustomName'] as String?,
  careerLevel: json['careerLevel'] as String?,
  memberCount: (json['memberCount'] as num?)?.toInt(),
  regionCode: json['regionCode'] as String?,
  districtCodes:
      (json['districtCodes'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      [],
  introduction: json['introduction'] as String?,
  profileImageUrl: json['profileImageUrl'] as String?,
  snsLinks:
      (json['snsLinks'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      [],
  photos:
      (json['photos'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      [],
  videos:
      (json['videos'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      [],
  members:
      (json['members'] as List<dynamic>?)
          ?.map((e) => BandMemberDto.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  isMyBand: json['isMyBand'] as bool,
  inviteCode: json['inviteCode'] as String?,
  myRole: json['myRole'] as String?,
);

Map<String, dynamic> _$BandUpdateRequestDtoToJson(
  BandUpdateRequestDto instance,
) => <String, dynamic>{
  'name': instance.name,
  'genreCodes': instance.genreCodes,
  'genreCustomName': instance.genreCustomName,
  'positionCodes': instance.positionCodes,
  'positionCustomName': instance.positionCustomName,
  'careerLevel': instance.careerLevel,
  'regionCode': instance.regionCode,
  'districtCodes': instance.districtCodes,
  'introduction': instance.introduction,
  'profileImageUrl': instance.profileImageUrl,
  'snsLinks': instance.snsLinks,
  'photos': instance.photos,
  'videos': instance.videos,
};

BandMemberDto _$BandMemberDtoFromJson(Map<String, dynamic> json) =>
    BandMemberDto(
      userId: (json['userId'] as num).toInt(),
      nickname: json['nickname'] as String?,
      profileImageUrl: json['profileImageUrl'] as String?,
      role: json['role'] as String,
      positionCodes:
          (json['positionCodes'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      positionCustomName: json['positionCustomName'] as String?,
    );

BandConcertListDto _$BandConcertListDtoFromJson(Map<String, dynamic> json) =>
    BandConcertListDto(
      concerts:
          (json['concerts'] as List<dynamic>?)
              ?.map((e) => BandConcertDto.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );

BandConcertDto _$BandConcertDtoFromJson(Map<String, dynamic> json) =>
    BandConcertDto(
      concertId: (json['concertId'] as num).toInt(),
      title: json['title'] as String,
      posterImageUrl: json['posterImageUrl'] as String?,
      performDate: json['performDate'] as String?,
      startTime: json['startTime'] as String?,
      region: json['region'] as String?,
      status: json['status'] as String,
      isHost: json['isHost'] as bool,
      teamCount: (json['teamCount'] as num?)?.toInt(),
    );

MyBandListDto _$MyBandListDtoFromJson(Map<String, dynamic> json) =>
    MyBandListDto(
      bands:
          (json['bands'] as List<dynamic>?)
              ?.map((e) => MyBandDto.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );

MyBandDto _$MyBandDtoFromJson(Map<String, dynamic> json) => MyBandDto(
  bandId: (json['bandId'] as num).toInt(),
  name: json['name'] as String,
  profileImageUrl: json['profileImageUrl'] as String?,
);
