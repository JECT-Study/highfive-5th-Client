import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';

final _complete = ScheduleDraft(
  title: '합동 리허설',
  type: ScheduleType.rehearsal,
  date: DateTime(2026, 10, 28),
  startTime: const ScheduleTime(14, 0),
  endTime: const ScheduleTime(17, 0),
  visibility: ScheduleVisibility.all,
);

void main() {
  test('필수 항목(이름·유형·날짜·시간·공개 범위)이 다 있으면 저장할 수 있다', () {
    expect(_complete.canSubmit, isTrue);
  });

  test('필수 항목이 하나라도 비면 저장할 수 없다', () {
    expect(const ScheduleDraft().canSubmit, isFalse);
    expect(_complete.copyWith(title: '   ').canSubmit, isFalse);
    expect(
      ScheduleDraft(
        title: '합주',
        date: DateTime(2026, 10, 28),
        visibility: ScheduleVisibility.all,
      ).canSubmit,
      isFalse,
    );
    expect(
      const ScheduleDraft(
        title: '합주',
        type: ScheduleType.practice,
        visibility: ScheduleVisibility.all,
      ).canSubmit,
      isFalse,
    );
    expect(
      ScheduleDraft(
        title: '합주',
        type: ScheduleType.practice,
        date: DateTime(2026, 10, 28),
      ).canSubmit,
      isFalse,
    );
  });

  test('우리 팀 공개는 팀을 하나 이상 골라야 한다', () {
    final team = _complete.copyWith(visibility: ScheduleVisibility.team);
    expect(team.canSubmit, isFalse);
    expect(team.copyWith(bandIds: {7}).canSubmit, isTrue);
  });

  test('시작·끝 시간은 필수이고 끝은 시작보다 늦어야 한다', () {
    expect(_complete.copyWith(startTime: () => null).canSubmit, isFalse);
    expect(_complete.copyWith(endTime: () => null).canSubmit, isFalse);
    final reversed = _complete.copyWith(
      startTime: () => const ScheduleTime(17, 0),
      endTime: () => const ScheduleTime(14, 0),
    );
    expect(reversed.hasTimeOrderIssue, isTrue);
    expect(reversed.canSubmit, isFalse);
    final same = _complete.copyWith(
      startTime: () => const ScheduleTime(14, 0),
      endTime: () => const ScheduleTime(14, 0),
    );
    expect(same.canSubmit, isFalse);
    final endOnly = _complete.copyWith(startTime: () => null);
    expect(endOnly.hasEndWithoutStart, isTrue);
    expect(endOnly.canSubmit, isFalse);
  });

  test('길이 제한을 넘으면 저장할 수 없다', () {
    expect(
      _complete
          .copyWith(memo: 'a' * (ScheduleDraft.memoMaxLength + 1))
          .canSubmit,
      isFalse,
    );
    expect(
      _complete
          .copyWith(title: 'a' * (ScheduleDraft.titleMaxLength + 1))
          .canSubmit,
      isFalse,
    );
  });

  test('수정 화면은 일정 값으로 채운다', () {
    final schedule = ConcertSchedule(
      scheduleId: 1,
      concertId: 5,
      title: '합동 리허설',
      type: ScheduleType.rehearsal,
      date: DateTime(2026, 10, 28),
      startTime: const ScheduleTime(14, 0),
      endTime: const ScheduleTime(17, 0),
      visibility: ScheduleVisibility.team,
      bands: const [ScheduleBand(bandId: 7, name: '소음공장')],
      authorName: '조하은',
      isMine: true,
      place: '홍대 합주실 A룸',
    );
    final draft = ScheduleDraft.of(schedule);
    expect(draft.title, '합동 리허설');
    expect(draft.bandIds, {7});
    expect(draft.place, '홍대 합주실 A룸');
    expect(draft.canSubmit, isTrue);
  });
}
