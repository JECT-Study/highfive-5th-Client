import 'package:json_annotation/json_annotation.dart';

import '../../models/recruit_post_draft.dart';

part 'recruit_post_create_request_dto.g.dart';

/// `POST /api/v1/concerts/{concertId}/recruit-posts` 요청 본문 (Swagger `RecruitPostRequest`).
@JsonSerializable(createFactory: false)
class RecruitPostCreateRequestDto {
  const RecruitPostCreateRequestDto({
    required this.wantedCareerLevel,
    required this.teamTypes,
    required this.deadline,
    required this.description,
  });

  /// [RecruitPostDraft.validate]를 통과한 값에서만 만든다.
  /// 팀 유형은 화면 칩 순서로 보내고, 소개는 앞뒤 공백을 뺀다.
  factory RecruitPostCreateRequestDto.fromDraft(RecruitPostDraft draft) {
    final deadline = draft.deadline!;
    String two(int value) => value.toString().padLeft(2, '0');
    return RecruitPostCreateRequestDto(
      wantedCareerLevel: draft.careerLevel!.code,
      teamTypes: [
        for (final type
            in draft.teamTypes.toList()
              ..sort((a, b) => a.index.compareTo(b.index)))
          type.code,
      ],
      deadline:
          '${deadline.year.toString().padLeft(4, '0')}-${two(deadline.month)}-${two(deadline.day)}',
      description: draft.description.trim(),
    );
  }

  final String wantedCareerLevel;
  final List<String> teamTypes;

  /// `yyyy-MM-dd`.
  final String deadline;
  final String description;

  Map<String, dynamic> toJson() => _$RecruitPostCreateRequestDtoToJson(this);
}
