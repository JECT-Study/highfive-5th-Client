// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'my_concerts_page_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MyConcertsPageDto _$MyConcertsPageDtoFromJson(Map<String, dynamic> json) =>
    MyConcertsPageDto(
      content: (json['content'] as List<dynamic>)
          .map((e) => MyConcertDto.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasNext: json['hasNext'] as bool,
    );

MyConcertDto _$MyConcertDtoFromJson(Map<String, dynamic> json) => MyConcertDto(
  concertId: (json['concertId'] as num).toInt(),
  title: json['title'] as String,
  status: $enumDecode(
    _$ConcertStatusEnumMap,
    json['status'],
    unknownValue: ConcertStatus.unknown,
  ),
  isHost: json['isHost'] as bool,
  performDate: json['performDate'] as String?,
  startTime: json['startTime'] as String?,
  place: json['place'] as String?,
  region: json['region'] as String?,
  posterImageUrl: json['posterImageUrl'] as String?,
);

const _$ConcertStatusEnumMap = {
  ConcertStatus.preparing: 'PREPARING',
  ConcertStatus.ended: 'ENDED',
  ConcertStatus.beforeRecruit: 'BEFORE_RECRUIT',
  ConcertStatus.recruiting: 'RECRUITING',
  ConcertStatus.selling: 'SELLING',
  ConcertStatus.salePaused: 'SALE_PAUSED',
  ConcertStatus.saleClosed: 'SALE_CLOSED',
  ConcertStatus.unknown: 'unknown',
};
