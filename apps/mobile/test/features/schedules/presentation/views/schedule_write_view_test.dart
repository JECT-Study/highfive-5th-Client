import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/presentation/providers/schedule_providers.dart';
import 'package:highfive/features/schedules/presentation/views/schedule_write_view.dart';
import 'package:highfive/features/schedules/presentation/widgets/schedule_date_sheet.dart';
import 'package:highfive/features/schedules/presentation/widgets/schedule_form.dart';
import 'package:highfive/features/schedules/presentation/widgets/schedule_time_sheet.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/show/calendar_day_cell.dart';

import '../../fake_schedule_repository.dart';

const _bands = [
  ScheduleBand(bandId: 7, name: '소음공장'),
  ScheduleBand(bandId: 8, name: '오프비트'),
];

Future<({FakeScheduleRepository repository, List<String> events})> _pump(
  WidgetTester tester, {
  int? scheduleId,
  List<ScheduleBand> bands = _bands,
  FakeScheduleRepository? repository,
}) async {
  final schedules =
      repository ?? FakeScheduleRepository(clock: () => DateTime(2026, 10, 2));
  final events = <String>[];
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        scheduleRepositoryProvider.overrideWithValue(schedules),
        scheduleMemberProvider.overrideWith(
          (ref, concertId) async => ScheduleMember(bands: bands),
        ),
        scheduleClockProvider.overrideWithValue(() => DateTime(2026, 10, 2)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: ScheduleWriteView(
          concertId: 5,
          scheduleId: scheduleId,
          onClose: () => events.add('close'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (repository: schedules, events: events);
}

AppButton _submit(WidgetTester tester) =>
    tester.widget<AppButton>(find.byKey(ScheduleForm.submitKey));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _fillRequired(WidgetTester tester) async {
  await tester.enterText(find.byKey(ScheduleForm.titleKey), '합동 리허설');
  await _tap(tester, find.byKey(ScheduleForm.typeKey(ScheduleType.rehearsal)));
  await _tap(tester, find.byKey(ScheduleForm.dateKey));
  await tester.tap(
    find.byKey(ScheduleDateSheet.dayKey(DateTime(2026, 10, 28))),
  );
  await tester.pump();
  await tester.tap(find.byKey(ScheduleDateSheet.confirmKey));
  await tester.pumpAndSettle();
}

CalendarDayCell _day(WidgetTester tester, DateTime date) =>
    tester.widget<CalendarDayCell>(find.byKey(ScheduleDateSheet.dayKey(date)));

void main() {
  testWidgets('좁은 화면에서 긴 글을 입력할 때 마지막 줄과 저장 버튼이 키보드 위에 보인다', (tester) async {
    await _pump(tester);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(404, 568)
      ..padding = const FakeViewPadding(top: 32, right: 84, bottom: 34)
      ..viewPadding = const FakeViewPadding(top: 32, right: 84, bottom: 34);
    addTearDown(tester.view.reset);

    await tester.pumpAndSettle();
    final area = find.byKey(ScheduleForm.memoKey);
    await tester.ensureVisible(area);
    await tester.pumpAndSettle();
    final edit = find.descendant(of: area, matching: find.byType(EditableText));
    await tester.showKeyboard(edit);

    tester.view
      ..padding = const FakeViewPadding(top: 32, right: 84)
      ..viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();

    await tester.enterText(edit, List.filled(22, '리허설').join('\n'));
    await tester.pumpAndSettle();
    final editable = tester.state<EditableTextState>(edit);
    final render = editable.renderEditable;
    final local = render.getLocalRectForCaret(
      editable.textEditingValue.selection.extent,
    );
    final caret = local.shift(render.localToGlobal(Offset.zero));
    final button = find.byKey(ScheduleForm.submitKey);
    expect(button.hitTestable(), findsOneWidget);
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(568 - 320));
    final viewport = tester.getRect(find.byType(SingleChildScrollView).first);
    expect(caret.top, greaterThanOrEqualTo(viewport.top));
    expect(caret.bottom, lessThanOrEqualTo(viewport.bottom));
    expect(caret.right, lessThanOrEqualTo(404 - 84));
  });

  testWidgets('일정 입력과 등록 버튼은 키보드가 올라와도 같은 안전 영역을 지킨다', (tester) async {
    await _pump(tester);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678)
      ..viewPadding = const FakeViewPadding(right: 84, bottom: 34)
      ..padding = const FakeViewPadding(right: 84, bottom: 34);
    await tester.pumpAndSettle();
    final title = find.byKey(ScheduleForm.titleKey);
    final submit = find.byKey(ScheduleForm.submitKey);
    expect(tester.getRect(title).right, 466 - 84 - AppSpacing.x5);
    expect(tester.getRect(submit).right, tester.getRect(title).right);
    expect(tester.getRect(submit).bottom, 678 - 34 - AppSpacing.x5);
    tester.view
      ..padding = const FakeViewPadding(right: 84)
      ..viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    expect(tester.getRect(submit).bottom, 678 - 260 - AppSpacing.x5);
    expect(tester.getRect(submit).right, tester.getRect(title).right);
  });

  testWidgets('필수 항목을 다 채워야 등록하기가 눌리고, 등록하면 닫는다', (tester) async {
    final result = await _pump(tester);
    expect(_submit(tester).onPressed, isNull);

    await _fillRequired(tester);
    expect(_submit(tester).onPressed, isNull);
    await _tap(
      tester,
      find.byKey(ScheduleForm.visibilityKey(ScheduleVisibility.all)),
    );
    expect(_submit(tester).onPressed, isNotNull);

    await _tap(tester, find.byKey(ScheduleForm.submitKey));
    expect(result.events, ['close']);
    final saved = (await result.repository.fetchSchedules(
      5,
      DateTime(2026, 10),
    )).single;
    expect(saved.title, '합동 리허설');
    expect(saved.type, ScheduleType.rehearsal);
    expect(saved.date, DateTime(2026, 10, 28));
    expect(saved.visibility, ScheduleVisibility.all);
    expect(saved.startTime, isNull);
  });

  testWidgets('두 팀에 속하면 우리 팀 공개에서 팀을 골라야 등록할 수 있다', (tester) async {
    await _pump(tester);
    await _fillRequired(tester);
    expect(find.byKey(ScheduleForm.teamPickerKey), findsNothing);

    await _tap(
      tester,
      find.byKey(ScheduleForm.visibilityKey(ScheduleVisibility.team)),
    );
    expect(find.byKey(ScheduleForm.teamPickerKey), findsOneWidget);
    expect(_submit(tester).onPressed, isNull);
    await _tap(tester, find.byKey(ScheduleForm.bandKey(8)));
    expect(_submit(tester).onPressed, isNotNull);
  });

  testWidgets('한 팀이면 팀을 고르지 않아도 우리 팀 공개로 등록할 수 있다', (tester) async {
    await _pump(tester, bands: const [ScheduleBand(bandId: 7, name: '소음공장')]);
    await _fillRequired(tester);
    await _tap(
      tester,
      find.byKey(ScheduleForm.visibilityKey(ScheduleVisibility.team)),
    );
    expect(find.byKey(ScheduleForm.teamPickerKey), findsNothing);
    expect(_submit(tester).onPressed, isNotNull);
  });

  testWidgets('시간 선택 중 화면 높이가 줄어들면 목록을 안전 영역 안에서 스크롤한다', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byKey(ScheduleForm.startTimeKey));
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(678, 360)
      ..viewPadding = const FakeViewPadding(left: 84, bottom: 34)
      ..padding = const FakeViewPadding(left: 84, bottom: 34);
    await tester.pumpAndSettle();
    final times = find.descendant(
      of: find.byType(ScheduleTimeSheet),
      matching: find.byType(ListView),
    );
    final bounds = tester.getRect(times);
    expect(bounds.left, greaterThanOrEqualTo(84));
    expect(bounds.bottom, lessThanOrEqualTo(360 - 34));
    final last = find.byKey(
      ScheduleTimeSheet.timeKey(const ScheduleTime(23, 30)),
    );
    await tester.scrollUntilVisible(
      last,
      150,
      scrollable: find.descendant(of: times, matching: find.byType(Scrollable)),
    );
    await _tap(tester, last);
    expect(find.byType(ScheduleTimeSheet), findsNothing);
  });

  testWidgets('끝나는 시간이 시작보다 빠르면 안내하고 저장하지 않는다', (tester) async {
    await _pump(tester);
    await _fillRequired(tester);
    await _tap(
      tester,
      find.byKey(ScheduleForm.visibilityKey(ScheduleVisibility.all)),
    );

    await _tap(tester, find.byKey(ScheduleForm.startTimeKey));
    await _tap(
      tester,
      find.byKey(ScheduleTimeSheet.timeKey(const ScheduleTime(19, 0))),
    );
    await _tap(tester, find.byKey(ScheduleForm.endTimeKey));
    await tester.scrollUntilVisible(
      find.byKey(ScheduleTimeSheet.timeKey(const ScheduleTime(17, 0))),
      -100,
      scrollable: find.descendant(
        of: find.byType(ScheduleTimeSheet),
        matching: find.byType(Scrollable),
      ),
    );
    await _tap(
      tester,
      find.byKey(ScheduleTimeSheet.timeKey(const ScheduleTime(17, 0))),
    );
    expect(find.byKey(ScheduleForm.timeErrorKey), findsOneWidget);
    expect(_submit(tester).onPressed, isNull);

    // 시작을 지우면 끝도 지워져 다시 저장할 수 있다.
    await _tap(tester, find.byKey(ScheduleForm.startTimeKey));
    await tester.scrollUntilVisible(
      find.byKey(ScheduleTimeSheet.clearKey),
      -500,
      scrollable: find.descendant(
        of: find.byType(ScheduleTimeSheet),
        matching: find.byType(Scrollable),
      ),
    );
    await _tap(tester, find.byKey(ScheduleTimeSheet.clearKey));
    expect(find.byKey(ScheduleForm.timeErrorKey), findsNothing);
    expect(_submit(tester).onPressed, isNotNull);
  });

  testWidgets('내 일정은 원래 값으로 채운 폼에서 고치고 닫는다', (tester) async {
    final repository = FakeScheduleRepository(
      clock: () => DateTime(2026, 10, 2),
    );
    final id = await repository.create(
      5,
      ScheduleDraft(
        title: '합동 리허설',
        type: ScheduleType.rehearsal,
        date: DateTime(2026, 10, 28),
        visibility: ScheduleVisibility.all,
      ),
      myBands: _bands,
    );
    final result = await _pump(tester, scheduleId: id, repository: repository);
    expect(find.byKey(ScheduleWriteView.formKey), findsOneWidget);
    expect(_submit(tester).onPressed, isNotNull);

    await tester.enterText(find.byKey(ScheduleForm.titleKey), '최종 리허설');
    await _tap(tester, find.byKey(ScheduleForm.submitKey));
    expect(result.events, ['close']);
    expect((await repository.fetchSchedule(5, id)).title, '최종 리허설');
  });

  testWidgets('일정 등록 중 날짜가 지나면 이전 선택을 확인할 수 없다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.concertDark,
        home: Scaffold(
          body: ScheduleDateSheet(
            today: DateTime(2026, 10, 2, 10),
            initialDate: DateTime(2026, 10, 1),
            allowsPastDates: false,
          ),
        ),
      ),
    );
    expect(_day(tester, DateTime(2026, 10, 1)).selected, isFalse);
    expect(
      tester
          .widget<AppButton>(find.byKey(ScheduleDateSheet.confirmKey))
          .onPressed,
      isNull,
    );
  });

  testWidgets('등록은 오늘 이전 날짜를 고를 수 없다 (서버가 받지 않는다)', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byKey(ScheduleForm.dateKey));

    expect(
      tester
          .widget<IconButton>(find.byKey(ScheduleDateSheet.previousMonthKey))
          .onPressed,
      isNull,
    );
    expect(_day(tester, DateTime(2026, 10, 1)).onTap, isNull);
    expect(_day(tester, DateTime(2026, 10, 2)).onTap, isNotNull);
  });

  testWidgets('수정은 지난 날짜도 고를 수 있다', (tester) async {
    final repository = FakeScheduleRepository(
      clock: () => DateTime(2026, 10, 2),
    );
    final id = await repository.create(
      5,
      ScheduleDraft(
        title: '합동 리허설',
        type: ScheduleType.rehearsal,
        date: DateTime(2026, 10, 28),
        visibility: ScheduleVisibility.all,
      ),
    );
    await _pump(tester, scheduleId: id, repository: repository);
    await _tap(tester, find.byKey(ScheduleForm.dateKey));

    expect(
      tester
          .widget<IconButton>(find.byKey(ScheduleDateSheet.previousMonthKey))
          .onPressed,
      isNotNull,
    );
    expect(_day(tester, DateTime(2026, 10, 1)).onTap, isNotNull);
  });

  testWidgets('남의 일정·없는 일정은 고칠 수 없다고 안내한다', (tester) async {
    final repository = FakeScheduleRepository(
      seedSamples: true,
      clock: () => DateTime(2026, 10, 2),
    );
    final sample = (await repository.fetchSchedules(
      5,
      DateTime(2026, 10),
    )).first;
    await _pump(tester, scheduleId: sample.scheduleId, repository: repository);
    expect(find.byKey(ScheduleWriteView.unavailableKey), findsOneWidget);
    expect(find.byKey(ScheduleWriteView.formKey), findsNothing);

    await _pump(tester, scheduleId: 999);
    expect(find.byKey(ScheduleWriteView.unavailableKey), findsOneWidget);
  });

  testWidgets('이 공연에 내 팀이 없으면 등록할 수 없다고 안내한다', (tester) async {
    await _pump(tester, bands: const []);
    expect(find.byKey(ScheduleWriteView.unavailableKey), findsOneWidget);
  });
}
