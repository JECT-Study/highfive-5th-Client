import 'package:json_annotation/json_annotation.dart';

part 'concert_create_dto.g.dart';

/// `POST /api/v1/concerts` 요청 본문 (docs/api/concert-create.md, Swagger `ConcertCreateRequest`).
///
/// 장소가 미정이면 위치 필드를 생략한다. 좌표는 쌍으로 보낸다.
@JsonSerializable(createFactory: false)
class ConcertCreateRequestDto {
  const ConcertCreateRequestDto({
    required this.bandId,
    required this.title,
    required this.genres,
    required this.genreCustomName,
    required this.recruitTeamCount,
    required this.performDate,
    this.startTime,
    this.endTime,
    this.place,
    this.address,
    this.region,
    this.latitude,
    this.longitude,
    required this.rentalFee,
    this.posterImageUrl,
  });

  /// 주최할 밴드. 이 밴드가 주최 팀(라인업 1번)이 된다.
  final int bandId;
  final String title;

  /// 장르 코드 (`ROCK` 등).
  final List<String> genres;

  /// 직접입력(ETC)으로 적은 장르. ETC를 고르지 않으면 null을 보낸다.
  final String? genreCustomName;

  /// 모집할 팀 수 (주최 팀 제외).
  final int recruitTeamCount;

  /// `yyyy-MM-dd`.
  final String performDate;

  /// `HH:mm:ss`. 미정이면 둘 다 생략한다.
  @JsonKey(includeIfNull: false)
  final String? startTime;

  @JsonKey(includeIfNull: false)
  final String? endTime;

  @JsonKey(includeIfNull: false)
  final String? place;

  @JsonKey(includeIfNull: false)
  final String? address;

  @JsonKey(includeIfNull: false)
  final String? region;

  @JsonKey(includeIfNull: false)
  final double? latitude;

  @JsonKey(includeIfNull: false)
  final double? longitude;

  /// 전체 대관비(원). 미정이면 null을 보낸다.
  final int? rentalFee;

  /// 저장소에 업로드한 포스터의 fileUrl. 사진을 고르지 않았으면 생략한다.
  @JsonKey(includeIfNull: false)
  final String? posterImageUrl;

  Map<String, dynamic> toJson() => _$ConcertCreateRequestDtoToJson(this);
}

/// `POST /api/v1/concerts` 응답의 `data`.
@JsonSerializable(createToJson: false)
class ConcertCreateResponseDto {
  const ConcertCreateResponseDto({required this.concertId});

  factory ConcertCreateResponseDto.fromJson(Map<String, dynamic> json) =>
      _$ConcertCreateResponseDtoFromJson(json);

  /// 서버가 만든 공연 ID. 양의 정수가 아니면(예: 12.5) 응답을 해석하지 못한 것으로 본다.
  @JsonKey(fromJson: _positiveId)
  final int concertId;
}

int _positiveId(Object? json) => switch (json) {
  final int id when id > 0 => id,
  _ => throw FormatException('concertId가 양의 정수가 아니다: $json'),
};
