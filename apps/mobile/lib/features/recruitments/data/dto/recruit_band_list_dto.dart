import 'package:json_annotation/json_annotation.dart';

import '../../models/recruit_band_summary.dart';
import '../../models/recruit_post_options.dart';

part 'recruit_band_list_dto.g.dart';

/// 팀 검색 응답의 `data` (`PageResponseBandSummaryResponse`) 중 앱이 쓰는 필드.
@JsonSerializable(createToJson: false)
class RecruitBandListDto {
  const RecruitBandListDto({
    required this.content,
    required this.hasNext,
    this.totalElements = 0,
  });

  factory RecruitBandListDto.fromJson(Map<String, dynamic> json) =>
      _$RecruitBandListDtoFromJson(json);

  final List<RecruitBandSummaryDto> content;
  final bool hasNext;

  /// 조건에 맞는 팀 전체 수 (`팀 8`).
  final int totalElements;

  ({List<RecruitBandSummary> items, bool hasNext, int totalCount}) toModel() =>
      (
        items: [for (final band in content) band.toModel()],
        hasNext: hasNext,
        totalCount: totalElements,
      );
}

/// 팀 한 줄 (`BandSummaryResponse`).
@JsonSerializable(createToJson: false)
class RecruitBandSummaryDto {
  const RecruitBandSummaryDto({
    required this.bandId,
    required this.name,
    this.profileImageUrl,
    this.genres = const [],
    this.careerLevel,
    this.region,
    this.memberCount = 0,
  });

  factory RecruitBandSummaryDto.fromJson(Map<String, dynamic> json) =>
      _$RecruitBandSummaryDtoFromJson(json);

  final int bandId;
  final String name;
  final String? profileImageUrl;
  final List<String> genres;

  /// 밴드 연주 기간 `UNDER_1Y`·`Y1_TO_3`·`OVER_3Y`·`OVER_5Y`. 공고의 연주 기간과 코드가 다르다.
  final String? careerLevel;
  final String? region;
  final int memberCount;

  /// 밴드 연주 기간 코드 → 글자 (Swagger `BandSummaryResponse.careerLevel`).
  static const _careerLabels = {
    'UNDER_1Y': '1년 미만',
    'Y1_TO_3': '1~3년',
    'OVER_3Y': '3년 이상',
    'OVER_5Y': '5년 이상',
  };

  RecruitBandSummary toModel() => RecruitBandSummary(
    bandId: bandId,
    name: name,
    profileImageUrl: profileImageUrl?.isEmpty ?? true ? null : profileImageUrl,
    genres: [
      for (final code in genres)
        ?RecruitGenre.values.where((genre) => genre.code == code).firstOrNull,
    ],
    careerLabel: _careerLabels[careerLevel],
    regionCode: region,
    memberCount: memberCount,
  );
}
