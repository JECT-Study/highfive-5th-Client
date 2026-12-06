import 'package:json_annotation/json_annotation.dart';

import '../../models/band_options.dart';

part 'band_codes_dto.g.dart';

/// `GET /api/v1/codes?types=GENRE,POSITION,CAREER_LEVEL,REGION` 응답의 `data`
/// (docs/api/band-create.md).
@JsonSerializable(createToJson: false)
class BandCodesDto {
  const BandCodesDto({
    required this.genres,
    required this.positions,
    required this.careerLevels,
    required this.regions,
  });

  factory BandCodesDto.fromJson(Map<String, dynamic> json) =>
      _$BandCodesDtoFromJson(json);

  @JsonKey(name: 'GENRE')
  final List<BandCodeDto> genres;

  @JsonKey(name: 'POSITION')
  final List<BandCodeDto> positions;

  @JsonKey(name: 'CAREER_LEVEL')
  final List<BandCodeDto> careerLevels;

  @JsonKey(name: 'REGION')
  final List<BandCodeDto> regions;

  BandOptions toModel() => (
    genres: [for (final code in genres) code.toModel()],
    positions: [for (final code in positions) code.toModel()],
    careerLevels: [for (final code in careerLevels) code.toModel()],
    regions: [for (final code in regions) code.toModel()],
  );
}

/// `GET /api/v1/codes?types=DISTRICT&region=...` 응답의 `data`.
@JsonSerializable(createToJson: false)
class BandDistrictsDto {
  const BandDistrictsDto({required this.districts});

  factory BandDistrictsDto.fromJson(Map<String, dynamic> json) =>
      _$BandDistrictsDtoFromJson(json);

  @JsonKey(name: 'DISTRICT')
  final List<BandCodeDto> districts;
}

@JsonSerializable(createToJson: false)
class BandCodeDto {
  const BandCodeDto({required this.code, required this.name});

  factory BandCodeDto.fromJson(Map<String, dynamic> json) =>
      _$BandCodeDtoFromJson(json);

  /// 생성 API로 보내는 값 (예: `SEOUL`).
  final String code;

  /// 화면 표시 이름 (예: `서울`).
  final String name;

  BandOption toModel() => (code: code, label: name);
}
