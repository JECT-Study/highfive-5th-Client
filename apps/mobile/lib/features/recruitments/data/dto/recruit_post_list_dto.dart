import 'package:json_annotation/json_annotation.dart';

import '../../models/recruit_post_options.dart';
import '../../models/recruit_post_summary.dart';

part 'recruit_post_list_dto.g.dart';

/// 공고 목록 응답의 `data` (`PageResponseRecruitPostSummaryResponse`) 중 앱이 쓰는 필드.
@JsonSerializable(createToJson: false)
class RecruitPostListDto {
  const RecruitPostListDto({
    required this.content,
    required this.hasNext,
    this.totalElements = 0,
  });

  factory RecruitPostListDto.fromJson(Map<String, dynamic> json) =>
      _$RecruitPostListDtoFromJson(json);

  final List<RecruitPostSummaryDto> content;

  /// 다음 페이지가 있다. false면 더 불러오지 않는다.
  final bool hasNext;

  /// 조건에 맞는 공고 전체 수. 탭(`공고 12`)과 필터 버튼(`공고 8개 보기`)에 보인다.
  final int totalElements;

  ({List<RecruitPostSummary> items, bool hasNext, int totalCount}) toModel() =>
      (
        items: [for (final post in content) post.toModel()],
        hasNext: hasNext,
        totalCount: totalElements,
      );
}

/// 목록의 공고 한 장 (`RecruitPostSummaryResponse`) 중 카드에 보이는 필드.
@JsonSerializable(createToJson: false)
class RecruitPostSummaryDto {
  const RecruitPostSummaryDto({
    required this.recruitPostId,
    required this.title,
    this.posterImageUrl,
    this.genres = const [],
    this.region,
    this.performDate,
    required this.status,
    this.deadline,
    this.wantedCareerLevel,
    this.joinedTeamCount = 0,
    this.recruitTeamCount = 0,
    this.isFavorite = false,
  });

  factory RecruitPostSummaryDto.fromJson(Map<String, dynamic> json) =>
      _$RecruitPostSummaryDtoFromJson(json);

  final int recruitPostId;
  final String title;
  final String? posterImageUrl;
  final List<String> genres;
  final String? region;

  /// `yyyy-MM-dd`. 화면이 형식을 확인한다.
  final String? performDate;

  /// `RECRUITING` / `CLOSED`.
  final String status;

  /// `yyyy-MM-dd`.
  final String? deadline;
  final String? wantedCareerLevel;
  final int joinedTeamCount;
  final int recruitTeamCount;
  final bool isFavorite;

  /// 앱이 모르는 코드는 빼고, 날짜 형식이 다르면 비워 둔다.
  RecruitPostSummary toModel() => RecruitPostSummary(
    recruitPostId: recruitPostId,
    title: title,
    posterImageUrl: posterImageUrl?.isEmpty ?? true ? null : posterImageUrl,
    genres: [
      for (final code in genres)
        ?RecruitGenre.values.where((genre) => genre.code == code).firstOrNull,
    ],
    region: region ?? '',
    closed: status != 'RECRUITING',
    deadline: _date(deadline),
    careerLevel: RecruitCareerLevel.values
        .where((level) => level.code == wantedCareerLevel)
        .firstOrNull,
    joinedTeamCount: joinedTeamCount,
    recruitTeamCount: recruitTeamCount,
    favorite: isFavorite,
    performDate: performDate,
  );

  static DateTime? _date(String? value) =>
      value != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)
      ? DateTime.tryParse(value)
      : null;
}
