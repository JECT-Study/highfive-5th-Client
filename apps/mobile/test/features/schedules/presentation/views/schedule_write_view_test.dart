import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/schedules/models/concert_schedule.dart';
import 'package:highfive/features/schedules/models/schedule_draft.dart';
import 'package:highfive/features/schedules/models/schedule_place.dart';
import 'package:highfive/features/schedules/presentation/providers/schedule_providers.dart';
import 'package:highfive/features/schedules/presentation/view_models/schedule_form_view_model.dart';
import 'package:highfive/features/schedules/presentation/views/schedule_write_view.dart';
import 'package:highfive/features/schedules/presentation/widgets/schedule_date_sheet.dart';
import 'package:highfive/features/schedules/presentation/widgets/schedule_form.dart';
import 'package:highfive/features/schedules/presentation/widgets/schedule_time_sheet.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/app_text_field.dart';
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
  Future<SchedulePlace?> Function(BuildContext)? onPickPlace,
  ThemeData? theme,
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
        theme: theme ?? AppTheme.light,
        home: ScheduleWriteView(
          concertId: 5,
          scheduleId: scheduleId,
          onClose: () => events.add('close'),
          onPickPlace: onPickPlace,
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
  await _pickTime(tester, ScheduleForm.startTimeKey, const ScheduleTime(19, 0));
  await _pickTime(tester, ScheduleForm.endTimeKey, const ScheduleTime(21, 0));
}

/// 시간 칸을 열어 [time]이 보일 때까지 목록을 내리거나 올려 고른다.
Future<void> _pickTime(
  WidgetTester tester,
  Key field,
  ScheduleTime time,
) async {
  await _tap(tester, find.byKey(field));
  final row = find.byKey(ScheduleTimeSheet.timeKey(time));
  final list = find.descendant(
    of: find.byType(ScheduleTimeSheet),
    matching: find.byType(Scrollable),
  );
  final topTime = const ScheduleTime(18, 0);
  await tester.scrollUntilVisible(
    row,
    time.isAfter(topTime) ? 100 : -100,
    scrollable: list,
  );
  await _tap(tester, row);
}

CalendarDayCell _day(WidgetTester tester, DateTime date) =>
    tester.widget<CalendarDayCell>(find.byKey(ScheduleDateSheet.dayKey(date)));

void main() {
  const selected = SchedulePlace(
    name: '연습실',
    address: '서울 마포구 테스트로',
    latitude: 37.55,
    longitude: 126.92,
  );

  EditableText editor(WidgetTester tester, Key key) =>
      tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(key),
          matching: find.byType(EditableText),
        ),
      );

  testWidgets('같은 폼을 invalidate하면 제목·장소·메모 표시도 새 draft와 일치한다', (tester) async {
    await _pump(tester);
    final form = tester.state(find.byType(ScheduleForm));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ScheduleForm)),
    );
    for (final key in [
      ScheduleForm.titleKey,
      ScheduleForm.placeKey,
      ScheduleForm.memoKey,
    ]) {
      await tester.ensureVisible(find.byKey(key));
      await tester.enterText(find.byKey(key), '이전 입력');
    }
    container.invalidate(scheduleCreateProvider(5));
    await tester.pump();
    expect(tester.state(find.byType(ScheduleForm)), same(form));
    final draft = container.read(scheduleCreateProvider(5)).draft;
    expect(editor(tester, ScheduleForm.titleKey).controller.text, draft.title);
    expect(editor(tester, ScheduleForm.placeKey).controller.text, draft.place);
    expect(editor(tester, ScheduleForm.memoKey).controller.text, draft.memo);
    expect(draft.title, isEmpty);
    expect(draft.place, isEmpty);
    expect(draft.memo, isEmpty);
  });

  testWidgets('폼 수명 이전에 받은 입력 콜백은 새 draft를 덮어쓰지 않는다', (tester) async {
    await _pump(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ScheduleForm)),
    );
    final oldTitle = tester
        .widget<AppTextField>(find.byKey(ScheduleForm.titleKey))
        .onChanged!;
    final oldPlace = tester
        .widget<AppTextField>(find.byKey(ScheduleForm.placeKey))
        .onChanged!;
    container.invalidate(scheduleCreateProvider(5));
    await tester.pump();
    final model = container.read(scheduleCreateProvider(5).notifier);
    model.setTitle('새 입력');
    model.setPlace('새 장소');
    await tester.pump();
    oldTitle('늦은 이전 제목');
    oldPlace('늦은 이전 장소');
    await tester.pump();
    final draft = container.read(scheduleCreateProvider(5)).draft;
    expect(draft.title, '새 입력');
    expect(draft.place, '새 장소');
    expect(editor(tester, ScheduleForm.titleKey).controller.text, draft.title);
    expect(editor(tester, ScheduleForm.placeKey).controller.text, draft.place);
  });

  testWidgets('값이 같은 입력의 커서와 IME는 다른 필드 상태가 바뀌어도 유지한다', (tester) async {
    await _pump(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ScheduleForm)),
    );
    final model = container.read(scheduleCreateProvider(5).notifier);
    model.setTitle('조합 중');
    model.setPlace('기존 장소');
    await tester.pump();
    final controller = editor(tester, ScheduleForm.titleKey).controller;
    const composing = TextEditingValue(
      text: '조합 중',
      selection: TextSelection.collapsed(offset: 2),
      composing: TextRange(start: 0, end: 2),
    );
    controller.value = composing;
    model.setMemo('다른 필드 변경');
    await tester.pump();
    expect(controller.value, composing);
    expect(editor(tester, ScheduleForm.memoKey).controller.text, '다른 필드 변경');
    model.setPlace('바뀐 장소');
    await tester.pump();
    expect(controller.value, composing);
    expect(editor(tester, ScheduleForm.placeKey).controller.text, '바뀐 장소');
  });

  testWidgets('이전 폼 수명에서 연 날짜 시트는 새 draft 날짜를 덮어쓰지 않는다', (tester) async {
    await _pump(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ScheduleForm)),
    );
    await _tap(tester, find.byKey(ScheduleForm.dateKey));
    container.invalidate(scheduleCreateProvider(5));
    await tester.pump();
    await tester.tap(
      find.byKey(ScheduleDateSheet.dayKey(DateTime(2026, 10, 28))),
    );
    await tester.pump();
    await tester.tap(find.byKey(ScheduleDateSheet.confirmKey));
    await tester.pumpAndSettle();
    expect(container.read(scheduleCreateProvider(5)).draft.date, isNull);
  });

  testWidgets('선택 장소 총 길이를 안내하고 직접 수정으로 잘림 없이 복구할 수 있다', (tester) async {
    final overlength = SchedulePlace(
      name: '연습실',
      address: '긴 주소' * 60,
      latitude: 37.55,
      longitude: 126.92,
    );
    await _pump(tester, onPickPlace: (_) async => overlength);
    await _fillRequired(tester);
    await _tap(
      tester,
      find.byKey(ScheduleForm.visibilityKey(ScheduleVisibility.all)),
    );
    await _tap(tester, find.byKey(ScheduleForm.searchPlaceKey));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ScheduleForm)),
    );
    final before = container.read(scheduleCreateProvider(5)).draft;
    expect(before.selectedPlace?.address, overlength.address);
    expect(
      editor(tester, ScheduleForm.placeKey).controller.text,
      overlength.name,
    );
    expect(_submit(tester).onPressed, isNull);
    expect(
      tester.widget<Text>(find.byKey(ScheduleForm.placeLengthErrorKey)).data,
      contains('${before.storedPlace.length}/200'),
    );
    await tester.enterText(find.byKey(ScheduleForm.placeKey), '직접 수정한 장소');
    await tester.pump();
    final after = container.read(scheduleCreateProvider(5)).draft;
    expect(after.selectedPlace, isNull);
    expect(after.storedPlace, '직접 수정한 장소');
    expect(after.title, before.title);
    expect(after.date, before.date);
    expect(_submit(tester).onPressed, isNotNull);
    expect(find.byKey(ScheduleForm.placeLengthErrorKey), findsNothing);
  });

  testWidgets('직접 입력한 기존 장소 문장은 다른 상태 변경 뒤에도 그대로 유지한다', (tester) async {
    await _pump(tester);
    const legacy = '직접 입력 장소 (37.55, 126.92)';
    await tester.ensureVisible(find.byKey(ScheduleForm.placeKey));
    await tester.enterText(find.byKey(ScheduleForm.placeKey), legacy);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ScheduleForm)),
    );
    container.read(scheduleCreateProvider(5).notifier).setTitle('다른 필드 변경');
    await tester.pump();
    final draft = container.read(scheduleCreateProvider(5)).draft;
    expect(editor(tester, ScheduleForm.placeKey).controller.text, legacy);
    expect(draft.selectedPlace, isNull);
    expect(draft.storedPlace, legacy);
  });

  testWidgets('검색 선택은 기존 입력을 보존하고 직접 입력과 지우기는 좌표를 지운다', (tester) async {
    await _pump(tester, onPickPlace: (_) async => selected);
    await _fillRequired(tester);
    await _tap(
      tester,
      find.byKey(ScheduleForm.visibilityKey(ScheduleVisibility.all)),
    );
    await tester.enterText(find.byKey(ScheduleForm.memoKey), '기존 메모');
    await _tap(tester, find.byKey(ScheduleForm.searchPlaceKey));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ScheduleForm)),
    );
    final provider = scheduleCreateProvider(5);
    var draft = container.read(provider).draft;
    expect(draft.title, '합동 리허설');
    expect(draft.memo, '기존 메모');
    expect(draft.date, DateTime(2026, 10, 28));
    expect(draft.selectedPlace, same(selected));
    expect(find.text(selected.address), findsOneWidget);
    await tester.enterText(find.byKey(ScheduleForm.placeKey), '직접 입력');
    draft = container.read(provider).draft;
    expect(draft.place, '직접 입력');
    expect(draft.selectedPlace, isNull);
    await _tap(tester, find.byKey(ScheduleForm.searchPlaceKey));
    await tester.enterText(find.byKey(ScheduleForm.placeKey), '');
    expect(container.read(provider).draft.place, isEmpty);
    expect(container.read(provider).draft.selectedPlace, isNull);
  });

  testWidgets('수정 폼에서 검색 취소는 기존 장소와 나머지 값을 보존한다', (tester) async {
    final repository = FakeScheduleRepository();
    final id = await repository.create(
      5,
      ScheduleDraft(
        title: '기존 일정',
        type: ScheduleType.practice,
        date: DateTime(2026, 10, 28),
        visibility: ScheduleVisibility.team,
        bandIds: const {7},
        place: '기존 장소',
        memo: '기존 메모',
      ),
    );
    await _pump(
      tester,
      scheduleId: id,
      repository: repository,
      onPickPlace: (_) async => null,
    );
    await _tap(tester, find.byKey(ScheduleForm.searchPlaceKey));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ScheduleForm)),
    );
    final draft = container
        .read(scheduleEditProvider((concertId: 5, scheduleId: id)))
        .draft;
    expect(draft.place, '기존 장소');
    expect(draft.title, '기존 일정');
    expect(draft.memo, '기존 메모');
    expect(draft.visibility, ScheduleVisibility.team);
  });

  testWidgets('검색 연타를 막고 폼 폐기 후 늦은 선택을 무시한다', (tester) async {
    final selection = Completer<SchedulePlace?>();
    var calls = 0;
    await _pump(
      tester,
      onPickPlace: (_) {
        calls++;
        return selection.future;
      },
    );
    await _tap(tester, find.byKey(ScheduleForm.searchPlaceKey));
    await _tap(tester, find.byKey(ScheduleForm.searchPlaceKey));
    expect(calls, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    selection.complete(selected);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('검색 도중 폼 상태 수명이 바뀌면 늦은 장소 선택을 새 폼에 적용하지 않는다', (tester) async {
    final selection = Completer<SchedulePlace?>();
    await _pump(tester, onPickPlace: (_) => selection.future);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ScheduleForm)),
    );
    await _tap(tester, find.byKey(ScheduleForm.searchPlaceKey));
    container.invalidate(scheduleCreateProvider(5));
    await tester.pump();
    selection.complete(selected);
    await tester.pump();
    expect(
      container.read(scheduleCreateProvider(5)).draft.selectedPlace,
      isNull,
    );
    expect(container.read(scheduleCreateProvider(5)).draft.place, isEmpty);
    expect(tester.takeException(), isNull);
  });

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
    expect(saved.startTime, const ScheduleTime(19, 0));
    expect(saved.endTime, const ScheduleTime(21, 0));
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

    // _fillRequired는 19:00 ~ 21:00. 끝을 시작보다 앞으로 옮긴다.
    await _pickTime(tester, ScheduleForm.endTimeKey, const ScheduleTime(17, 0));
    expect(find.byKey(ScheduleForm.timeErrorKey), findsOneWidget);
    expect(_submit(tester).onPressed, isNull);

    // 끝을 다시 시작보다 뒤로 고르면 저장할 수 있다.
    await _pickTime(tester, ScheduleForm.endTimeKey, const ScheduleTime(21, 0));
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
        startTime: const ScheduleTime(14, 0),
        endTime: const ScheduleTime(17, 0),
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

  testWidgets('공연 화면(다크)에서 고른 공개 범위는 선택 색 바탕에 다른 색 글자로 보인다', (tester) async {
    await _pump(tester, theme: AppTheme.concertDark);
    final button = find.byKey(
      ScheduleForm.visibilityKey(ScheduleVisibility.team),
    );
    await _tap(tester, button);

    final colors = tester.element(button).colors;
    final background = tester
        .widget<Material>(
          find.descendant(of: button, matching: find.byType(Material)).first,
        )
        .color;
    final label = tester
        .widget<Text>(find.descendant(of: button, matching: find.byType(Text)))
        .style
        ?.color;
    expect(background, colors.selectionBackground);
    expect(label, colors.selectionForeground);
    expect(label, isNot(background));
  });

  testWidgets('날짜 시트는 월요일부터 보이고, 일정 있는 날에 점을 찍고, 고른 날짜를 버튼에 보인다', (
    tester,
  ) async {
    final asked = <DateTime>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.concertDark,
        home: Scaffold(
          body: ScheduleDateSheet(
            today: DateTime(2026, 10, 2),
            scheduledDays: (month) async {
              asked.add(month);
              return {DateTime(2026, 10, 5)};
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 월요일 시작이면 일요일 10.4는 10.1과 같은 줄 끝, 월요일 10.5는 다음 줄 처음이다.
    Offset at(int day) => tester.getTopLeft(
      find.byKey(ScheduleDateSheet.dayKey(DateTime(2026, 10, day))),
    );
    expect(at(4).dy, at(1).dy);
    expect(at(4).dx, greaterThan(at(1).dx));
    expect(at(5).dy, greaterThan(at(4).dy));
    expect(_day(tester, DateTime(2026, 10, 5)).marked, isTrue);
    expect(_day(tester, DateTime(2026, 10, 6)).marked, isFalse);

    final confirm = find.byKey(ScheduleDateSheet.confirmKey);
    final before = tester.widget<AppButton>(confirm).label;
    await tester.tap(
      find.byKey(ScheduleDateSheet.dayKey(DateTime(2026, 10, 28))),
    );
    await tester.pump();
    expect(tester.widget<AppButton>(confirm).label, isNot(before));
    expect(tester.widget<AppButton>(confirm).label, contains('10.28'));

    // 달을 오가도 같은 달은 다시 읽지 않는다.
    await tester.tap(find.byKey(ScheduleDateSheet.nextMonthKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ScheduleDateSheet.previousMonthKey));
    await tester.pumpAndSettle();
    expect(asked, [DateTime(2026, 10), DateTime(2026, 11)]);
  });

  testWidgets('등록은 오늘 이전 날짜를 고를 수 없다 (서버가 받지 않는다)', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byKey(ScheduleForm.dateKey));

    expect(
      tester
          .widget<AppIconButton>(find.byKey(ScheduleDateSheet.previousMonthKey))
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
          .widget<AppIconButton>(find.byKey(ScheduleDateSheet.previousMonthKey))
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
