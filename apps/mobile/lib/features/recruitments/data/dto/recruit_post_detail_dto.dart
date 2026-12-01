import 'package:json_annotation/json_annotation.dart';

import '../../models/recruit_post_draft.dart';
import '../../models/recruit_post_editable.dart';
import '../../models/recruit_post_options.dart';

part 'recruit_post_detail_dto.g.dart';

/// 공고 GET 응답의 `data` (`RecruitPostDetailResponse`) 중 수정 화면이 쓰는 필드.
/// 모집 현황·참여 밴드·찜·문의 여부는 공고 상세 화면이 생길 때 더한다.
@JsonSerializable(createToJson: false)
class RecruitPostDetailDto {
  const RecruitPostDetailDto({
    required this.recruitPostId,
    required this.status,
    required this.deadline,
    required this.wantedCareerLevel,
    required this.teamTypes,
    required this.description,
    required this.concert,
  });

  factory RecruitPostDetailDto.fromJson(Map<String, dynamic> json) =>
      _$RecruitPostDetailDtoFromJson(json);

  final int recruitPostId;

  /// `RECRUITING` / `CLOSED`.
  final String status;

  /// `yyyy-MM-dd`.
  final String deadline;
  final String wantedCareerLevel;
  final List<String> teamTypes;
  final String description;
  final RecruitPostConcertDto concert;

  /// 앱이 모르는 코드는 빼고, 날짜 형식이 다르면 비워 둬 다시 고르게 한다.
  RecruitPostEditable toModel() => RecruitPostEditable(
    recruitPostId: recruitPostId,
    closed: status != 'RECRUITING',
    draft: RecruitPostDraft(
      careerLevel: RecruitCareerLevel.values
          .where((level) => level.code == wantedCareerLevel)
          .firstOrNull,
      teamTypes: {
        for (final type in RecruitTeamType.values)
          if (teamTypes.contains(type.code)) type,
      },
      deadline: _date(deadline),
      description: description,
    ),
    performDate: _date(concert.performDate),
  );

  static DateTime? _date(String? value) =>
      value != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)
      ? DateTime.tryParse(value)
      : null;
}

/// 공고 GET의 `concert` (`ConcertInfo`) 중 수정 화면이 쓰는 필드.
@JsonSerializable(createToJson: false)
class RecruitPostConcertDto {
  const RecruitPostConcertDto({required this.concertId, this.performDate});

  factory RecruitPostConcertDto.fromJson(Map<String, dynamic> json) =>
      _$RecruitPostConcertDtoFromJson(json);

  final int concertId;

  /// `yyyy-MM-dd`. 미정이면 null.
  final String? performDate;
}
