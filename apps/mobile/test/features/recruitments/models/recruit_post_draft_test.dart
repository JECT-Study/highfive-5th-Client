import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/models/recruit_post_draft.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';

final _today = DateTime(2026, 11, 30);
final _valid = RecruitPostDraft(
  careerLevel: RecruitCareerLevel.any,
  teamTypes: const {RecruitTeamType.hobby},
  deadline: DateTime(2026, 12, 5),
  description: '함께할 팀을 찾아요',
);

Map<RecruitPostField, RecruitPostIssue> _validate(
  RecruitPostDraft draft, {
  DateTime? performDate,
}) => draft.validate(today: _today, performDate: performDate);

void main() {
  test('모든 값을 채우면 보낼 수 있다', () {
    expect(_validate(_valid, performDate: DateTime(2026, 12, 20)), isEmpty);
  });

  test('빈 폼은 네 칸 모두 비었다고 알린다', () {
    expect(_validate(const RecruitPostDraft()), {
      RecruitPostField.careerLevel: RecruitPostIssue.missing,
      RecruitPostField.teamTypes: RecruitPostIssue.missing,
      RecruitPostField.deadline: RecruitPostIssue.missing,
      RecruitPostField.description: RecruitPostIssue.missing,
    });
  });

  test('공백만 있는 소개는 빈 것으로 본다', () {
    expect(_validate(_valid.copyWith(description: '   \n ')), {
      RecruitPostField.description: RecruitPostIssue.missing,
    });
  });

  test('소개는 앞뒤 공백을 빼고 최대 길이까지 받는다', () {
    final max = 'a' * RecruitPostDraft.descriptionMaxLength;
    expect(_validate(_valid.copyWith(description: '  $max  ')), isEmpty);
    expect(_validate(_valid.copyWith(description: '${max}a')), {
      RecruitPostField.description: RecruitPostIssue.tooLong,
    });
  });

  test('마감일은 오늘부터 고를 수 있고 어제는 막는다', () {
    expect(
      _validate(_valid.copyWith(deadline: DateTime(2026, 11, 30, 23))),
      isEmpty,
    );
    expect(_validate(_valid.copyWith(deadline: DateTime(2026, 11, 29))), {
      RecruitPostField.deadline: RecruitPostIssue.pastDate,
    });
  });

  test('마감일은 공연 날짜와 같은 날까지 받고, 늦으면 막는다', () {
    final performDate = DateTime(2026, 12, 20);
    expect(
      _validate(
        _valid.copyWith(deadline: DateTime(2026, 12, 20)),
        performDate: performDate,
      ),
      isEmpty,
    );
    expect(
      _validate(
        _valid.copyWith(deadline: DateTime(2026, 12, 21)),
        performDate: performDate,
      ),
      {RecruitPostField.deadline: RecruitPostIssue.afterPerformDate},
    );
  });

  test('공연 날짜가 미정이면 마감일 상한을 보지 않는다', () {
    expect(_validate(_valid.copyWith(deadline: DateTime(2027, 6, 1))), isEmpty);
  });
}
