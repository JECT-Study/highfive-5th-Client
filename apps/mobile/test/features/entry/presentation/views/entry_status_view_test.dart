import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/data/repositories/synthetic_entry_repository.dart';
import 'package:highfive/features/entry/presentation/providers/entry_providers.dart';
import 'package:highfive/features/entry/presentation/views/entry_demo_view.dart';
import 'package:highfive/features/entry/presentation/widgets/entry_status_display.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';

Future<void> _mount(WidgetTester tester, SyntheticEntryRepository repository) =>
    tester.pumpWidget(
      ProviderScope(
        overrides: [entryRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(theme: AppTheme.light, home: const EntryDemoView()),
      ),
    );

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

LinearProgressIndicator _progress(WidgetTester tester) =>
    tester.widget<LinearProgressIndicator>(
      find.byKey(const ValueKey('entry_progress')),
    );

void main() {
  late SyntheticEntryRepository repository;

  setUp(() {
    repository = SyntheticEntryRepository(
      clock: () => DateTime.utc(2026, 11, 28, 9, 30),
    );
    addTearDown(repository.dispose);
  });

  testWidgets('liveRegion 라벨은 0/3에서 1/3과 권한 거절로 바뀌고 중복 읽을 값이나 자식이 없다', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    await _mount(tester, repository);
    final status = find.byKey(const ValueKey('entry_status_semantics'));
    void expectAnnouncement(String label) {
      final node = tester.getSemantics(status);
      final data = node.getSemanticsData();
      expect(data.label, label);
      expect(data.value, isEmpty);
      expect(tester.widget<Semantics>(status).properties.liveRegion, isTrue);
      var children = 0;
      node.visitChildren((_) {
        children++;
        return true;
      });
      expect(children, 0);
    }

    expectAnnouncement('입장 현황, 입금 확인 3명 중 0명 입장');

    repository.admit(repository.scope, 'demo-unit-1');
    await tester.pump();
    expectAnnouncement('입장 현황, 입금 확인 3명 중 1명 입장');

    repository.revokeOperator(repository.scope);
    await tester.pump();
    expectAnnouncement('입장 현황을 볼 권한이 없습니다');
  });

  testWidgets('다른 신청 취소 직후 아직 표시 중인 확정 CTA도 현재 선택을 입장시킨다', (tester) async {
    await _mount(tester, repository);
    await _tap(tester, 'entry_case_guest_1');
    final displayedConfirm = tester
        .widget<AppButton>(find.byKey(const ValueKey('entry_confirm')))
        .onPressed!;

    repository.cancelBooking('demo-booking-confirmed');
    // rebuild 전의 실제 표시 콜백이다. 결과 객체가 갱신돼도 선택은 같다.
    displayedConfirm();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('entry_complete')), findsOneWidget);
    expect(repository.totals(repository.scope)!.entered, 1);
    expect(_progress(tester).value, 0.5);
  });

  testWidgets('같은 티켓의 상세를 닫고 다시 열면 과거 CTA는 새 선택을 소비하지 않는다', (tester) async {
    await _mount(tester, repository);
    await _tap(tester, 'entry_case_guest_1');
    final previousConfirm = tester
        .widget<AppButton>(find.byKey(const ValueKey('entry_confirm')))
        .onPressed!;
    await _tap(tester, 'entry_close_result');
    await _tap(tester, 'entry_case_guest_1');

    previousConfirm();
    await tester.pump();

    expect(find.byKey(const ValueKey('entry_result')), findsOneWidget);
    expect(repository.totals(repository.scope)!.entered, 0);
    await _tap(tester, 'entry_confirm');
    expect(find.byKey(const ValueKey('entry_complete')), findsOneWidget);
    expect(repository.totals(repository.scope)!.entered, 1);
  });

  for (final sample in const [
    (
      input: 'entry_case_unpaid',
      output: 'entry_unpaid',
      booking: 'demo-booking-pending',
    ),
    (
      input: 'entry_case_expired',
      output: 'entry_expired',
      booking: 'demo-booking-confirmed',
    ),
  ]) {
    testWidgets('${sample.output} 상세도 외부 취소 후 취소 안내로 바뀌고 권한 상실을 숨기지 않는다', (
      tester,
    ) async {
      await _mount(tester, repository);
      await _tap(tester, 'entry_dev_cases_toggle');
      await _tap(tester, sample.input);
      expect(find.byKey(ValueKey(sample.output)), findsOneWidget);

      repository.cancelBooking(sample.booking);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('entry_cancelled')), findsOneWidget);
      expect(find.byKey(const ValueKey('entry_guest_details')), findsNothing);
      expect(find.byKey(const ValueKey('entry_confirm')), findsNothing);
      repository.revokeOperator(repository.scope);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('entry_denied')), findsOneWidget);
      expect(find.byKey(const ValueKey('entry_guest_details')), findsNothing);
      expect(find.byKey(const ValueKey('entry_progress')), findsNothing);
    });
  }

  testWidgets('초기 현황은 0/3이고 외부 입장·재시도·취소가 입력 없이 표시된다', (tester) async {
    await _mount(tester, repository);
    expect(_progress(tester).value, 0);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('entry_totals'))).data,
      contains('입금 확인 3'),
    );

    repository.admit(repository.scope, 'demo-unit-1');
    await tester.pump();
    expect(_progress(tester).value, closeTo(1 / 3, 0.0001));
    final semantics = tester.widget<Semantics>(
      find.byKey(const ValueKey('entry_status_semantics')),
    );
    expect(semantics.properties.liveRegion, isTrue);
    expect(semantics.properties.label, contains('3명 중 1명'));
    expect(semantics.properties.value, isNull);

    repository.admit(repository.scope, 'demo-unit-1');
    repository.admit(repository.scope, 'demo-pending');
    repository.admit(repository.scope, 'demo-other');
    repository.cancelBooking('demo-booking-other');
    await tester.pump();
    expect(_progress(tester).value, closeTo(1 / 3, 0.0001));

    repository.cancelBooking('demo-booking-pair');
    await tester.pump();
    expect(_progress(tester).value, 0);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('entry_totals'))).data,
      contains('입금 확인 1'),
    );
  });

  testWidgets('권한 있는 실제 0/0 fixture는 거절과 구별되는 빈 진행 현황이다', (tester) async {
    // 새 테스트 라우트의 동일 원장에서 확인 신청 두 건만 취소한다.
    // 권한을 없애거나 0/0 모델만 주입해서 빈 상태를 가장하지 않는다.
    repository.cancelBooking('demo-booking-pair');
    repository.cancelBooking('demo-booking-confirmed');
    await _mount(tester, repository);

    expect(_progress(tester).value, 0);
    expect(find.byKey(const ValueKey('entry_status_empty')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('entry_totals'))).data,
      contains('입장 0 / 입금 확인 0'),
    );

    repository.revokeOperator(repository.scope);
    await tester.pump();
    expect(find.byKey(const ValueKey('entry_progress')), findsNothing);
    expect(find.byKey(const ValueKey('entry_status_empty')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('entry_totals'))).data,
      isNot(matches(RegExp(r'\d'))),
    );
  });

  testWidgets('외부 입장으로 선택이 중복이 되면 보관한 확정 콜백도 다음 매수를 쓰지 않는다', (tester) async {
    await _mount(tester, repository);
    await _tap(tester, 'entry_case_guest_1');
    final oldConfirm = tester
        .widget<AppButton>(find.byKey(const ValueKey('entry_confirm')))
        .onPressed!;

    repository.admit(repository.scope, 'demo-unit-1');
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('entry_duplicate')), findsOneWidget);
    expect(find.byKey(const ValueKey('entry_confirm')), findsNothing);
    oldConfirm();
    await tester.pump();
    expect(repository.totals(repository.scope)!.entered, 1);
    expect(_progress(tester).value, closeTo(1 / 3, 0.0001));

    await _tap(tester, 'entry_next_scan');
    await _tap(tester, 'entry_dev_cases_toggle');
    await _tap(tester, 'entry_case_guest_2');
    oldConfirm();
    await tester.pump();
    expect(find.byKey(const ValueKey('entry_result')), findsOneWidget);
    expect(repository.totals(repository.scope)!.entered, 1);
    await _tap(tester, 'entry_confirm');
    expect(repository.totals(repository.scope)!.entered, 2);
  });

  for (final change in ['cancel', 'scope', 'revoke', 'dispose']) {
    testWidgets('$change 외부 변경은 선택을 폐기하며 보관한 콜백으로 상세를 복구하지 않는다', (
      tester,
    ) async {
      await _mount(tester, repository);
      await _tap(tester, 'entry_case_guest_1');
      final oldConfirm = tester
          .widget<AppButton>(find.byKey(const ValueKey('entry_confirm')))
          .onPressed!;

      switch (change) {
        case 'cancel':
          repository.cancelBooking('demo-booking-pair');
        case 'scope':
          repository.activate('demo-concert', 'demo-operator');
        case 'revoke':
          repository.revokeOperator(repository.scope);
        case 'dispose':
          repository.dispose();
      }
      oldConfirm();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('entry_confirm')), findsNothing);
      expect(find.byKey(const ValueKey('entry_guest_details')), findsNothing);
      if (change == 'cancel') {
        expect(find.byKey(const ValueKey('entry_cancelled')), findsOneWidget);
        expect(_progress(tester).value, 0);
      } else {
        expect(find.byKey(const ValueKey('entry_denied')), findsOneWidget);
        expect(find.byKey(const ValueKey('entry_progress')), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('새 라우트 원장은 이전 라우트의 외부 입장을 표시하지 않고 해제 후 통지에 안전하다', (tester) async {
    await _mount(tester, repository);
    repository.admit(repository.scope, 'demo-unit-1');
    await tester.pump();
    expect(_progress(tester).value, closeTo(1 / 3, 0.0001));
    await tester.pumpWidget(const SizedBox.shrink());

    final fresh = SyntheticEntryRepository(
      clock: () => DateTime.utc(2026, 11, 28, 9, 30),
    );
    addTearDown(fresh.dispose);
    await _mount(tester, fresh);
    repository.admit(repository.scope, 'demo-unit-2');
    repository.cancelBooking('demo-booking-pair');
    await tester.pump();

    expect(_progress(tester).value, 0);
    expect(fresh.totals(fresh.scope)!.entered, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    fresh.revokeOperator(fresh.scope);
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('$width 폭과 큰 글자에서도 재사용 현황의 인원과 진행 표시가 보인다', (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      repository.admit(repository.scope, 'demo-unit-1');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [entryRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 844),
                textScaler: TextScaler.linear(2),
              ),
              child: const EntryDemoView(),
            ),
          ),
        ),
      );

      final display = find.byType(EntryStatusDisplay);
      final bounds = tester.getRect(display);
      expect(bounds.left, greaterThanOrEqualTo(0));
      expect(bounds.right, lessThanOrEqualTo(width));
      final viewport = Offset.zero & Size(width, 844);
      for (final childKey in ['entry_totals', 'entry_progress']) {
        final child = tester.getRect(find.byKey(ValueKey(childKey)));
        expect(child.width, greaterThan(0), reason: childKey);
        expect(child.height, greaterThan(0), reason: childKey);
        expect(
          child.left,
          greaterThanOrEqualTo(viewport.left),
          reason: childKey,
        );
        expect(child.top, greaterThanOrEqualTo(viewport.top), reason: childKey);
        expect(
          child.right,
          lessThanOrEqualTo(viewport.right),
          reason: childKey,
        );
        expect(
          child.bottom,
          lessThanOrEqualTo(viewport.bottom),
          reason: childKey,
        );
        expect(child.left, greaterThanOrEqualTo(bounds.left), reason: childKey);
        expect(child.right, lessThanOrEqualTo(bounds.right), reason: childKey);
        expect(child.top, greaterThanOrEqualTo(bounds.top), reason: childKey);
        expect(
          child.bottom,
          lessThanOrEqualTo(bounds.bottom),
          reason: childKey,
        );
      }
      expect(
        tester.getRect(find.byKey(const ValueKey('entry_totals'))).bottom,
        lessThanOrEqualTo(
          tester.getRect(find.byKey(const ValueKey('entry_progress'))).top,
        ),
      );
      expect(_progress(tester).value, closeTo(1 / 3, 0.0001));
      expect(tester.takeException(), isNull);
    });
  }
}
