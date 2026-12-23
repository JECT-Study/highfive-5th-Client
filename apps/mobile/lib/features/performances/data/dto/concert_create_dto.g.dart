// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'concert_create_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Map<String, dynamic> _$ConcertCreateRequestDtoToJson(
  ConcertCreateRequestDto instance,
) => <String, dynamic>{
  'bandId': instance.bandId,
  'title': instance.title,
  'genres': instance.genres,
  'genreCustomName': instance.genreCustomName,
  'recruitTeamCount': instance.recruitTeamCount,
  'performDate': instance.performDate,
  'startTime': ?instance.startTime,
  'endTime': ?instance.endTime,
  'place': ?instance.place,
  'address': ?instance.address,
  'region': ?instance.region,
  'latitude': ?instance.latitude,
  'longitude': ?instance.longitude,
  'rentalFee': instance.rentalFee,
  'posterImageUrl': ?instance.posterImageUrl,
};

ConcertCreateResponseDto _$ConcertCreateResponseDtoFromJson(
  Map<String, dynamic> json,
) => ConcertCreateResponseDto(concertId: _positiveId(json['concertId']));
