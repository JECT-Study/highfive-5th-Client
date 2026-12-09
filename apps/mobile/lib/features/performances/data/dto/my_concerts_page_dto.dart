import 'package:json_annotation/json_annotation.dart';

import '../../models/concert_status.dart';
import '../../models/my_concert.dart';

part 'my_concerts_page_dto.g.dart';

@JsonSerializable(createToJson: false)
class MyConcertsPageDto {
  const MyConcertsPageDto({required this.content, required this.hasNext});

  factory MyConcertsPageDto.fromJson(Map<String, dynamic> json) =>
      _$MyConcertsPageDtoFromJson(json);

  final List<MyConcertDto> content;
  final bool hasNext;
}

/// 카드 한 장은 참여 중인 내 밴드 수에 관계없이 content의 공연 한 건이다.
@JsonSerializable(createToJson: false)
class MyConcertDto {
  const MyConcertDto({
    required this.concertId,
    required this.title,
    required this.status,
    required this.isHost,
    this.performDate,
    this.startTime,
    this.place,
    this.region,
    this.posterImageUrl,
  });

  factory MyConcertDto.fromJson(Map<String, dynamic> json) =>
      _$MyConcertDtoFromJson(json);

  final int concertId;
  final String title;
  @JsonKey(unknownEnumValue: ConcertStatus.unknown)
  final ConcertStatus status;
  final bool isHost;
  final String? performDate;
  final String? startTime;
  final String? place;
  final String? region;
  final String? posterImageUrl;

  bool get needsRegionName =>
      (place?.trim().isEmpty ?? true) && isConcertRegionCode(region);

  MyConcert toModel(Map<String, String> regionNames) => MyConcert(
    concertId: concertId,
    title: title,
    status: status,
    performDate: performDate,
    startTime: startTime,
    area: myConcertCardLocation(place, region, regionNames),
    isHost: isHost,
    posterImageUrl: (posterImageUrl?.trim().isEmpty ?? true)
        ? null
        : posterImageUrl,
  );
}
