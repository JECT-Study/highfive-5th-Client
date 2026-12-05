// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'band_codes_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BandCodesDto _$BandCodesDtoFromJson(Map<String, dynamic> json) => BandCodesDto(
  genres: (json['GENRE'] as List<dynamic>)
      .map((e) => BandCodeDto.fromJson(e as Map<String, dynamic>))
      .toList(),
  positions: (json['POSITION'] as List<dynamic>)
      .map((e) => BandCodeDto.fromJson(e as Map<String, dynamic>))
      .toList(),
  careerLevels: (json['CAREER_LEVEL'] as List<dynamic>)
      .map((e) => BandCodeDto.fromJson(e as Map<String, dynamic>))
      .toList(),
  regions: (json['REGION'] as List<dynamic>)
      .map((e) => BandCodeDto.fromJson(e as Map<String, dynamic>))
      .toList(),
);

BandDistrictsDto _$BandDistrictsDtoFromJson(Map<String, dynamic> json) =>
    BandDistrictsDto(
      districts: (json['DISTRICT'] as List<dynamic>)
          .map((e) => BandCodeDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

BandCodeDto _$BandCodeDtoFromJson(Map<String, dynamic> json) =>
    BandCodeDto(code: json['code'] as String, name: json['name'] as String);
