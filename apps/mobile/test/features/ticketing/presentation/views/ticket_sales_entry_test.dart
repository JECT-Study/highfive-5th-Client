import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_page_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_settings_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_sales_view_model.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_page_view.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_preview_workspace.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_sales_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/app_notice.dart';

import '../../sales_capture_fixture.dart';
import '../../settings_fixture.dart';

Future<void> _createPage(WidgetTester tester) async {
  Future<void> settings(String name) async {
    final finder = find.byKey(ValueKey('ticketSettings_$name'));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  await tester.tap(find.byKey(TicketPageView.createKey));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey('ticketSettings_price')),
    '15000',
  );
  await tester.enterText(
    find.byKey(const ValueKey('ticketSettings_capacity')),
    '120',
  );
  await settings('account');
  await settings('chooseDemo');
  await settings('contact');
  await settings('chooseDemo');
  final policy = find.byKey(const ValueKey('ticketSettings_refundPolicy'));
  await tester.ensureVisible(policy);
  await tester.enterText(policy, '데모 환불 규정');
  await settings('save');
  await tester.enterText(
    find.byKey(const ValueKey('ticketDescription_introduction')),
    '데모 합동공연 소개',
  );
  await tester.enterText(
    find.byKey(const ValueKey('ticketDescription_precautions')),
    '데모 공연 시작 전 입장',
  );
  final saveDescription = find.byKey(const ValueKey('ticketDescription_save'));
  await tester.ensureVisible(saveDescription);
  await tester.pumpAndSettle();
  await tester.tap(saveDescription);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadSalesCaptureFonts);
  testWidgets('실제 생성·설정 진입 후 마감과 다시 만들기 미리보기가 같은 페이지를 유지한다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 844);
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        ticketSettingsClockProvider.overrideWithValue(() => settingsNow),
        ticketSalesRepositoryProvider.overrideWithValue(
          TicketSalesRepository(now: () => DateTime(2026, 11, 28)),
        ),
      ],
    );
    addTearDown(container.dispose);
    Widget app() => UncontrolledProviderScope(
      container: container,
      child: RepaintBoundary(
        key: salesCaptureKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: const TicketPreviewWorkspace(role: TicketRole.organizer),
        ),
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byType(TicketSalesSection), findsNothing);
    await _createPage(tester);

    expect(find.byType(TicketSalesSection), findsOneWidget);
    expect(find.byKey(const ValueKey(TicketSalesStatus.open)), findsOneWidget);
    expect(find.byKey(const ValueKey('ticketSharing_open')), findsOneWidget);
    await captureSalesWidget(tester, 'entry-open-320');
    final toggle = find.byKey(const ValueKey('sales_toggle'));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppDialog),
            matching: find.byType(AppButton),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey(TicketSalesStatus.paused)),
      findsOneWidget,
    );
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey(TicketSalesStatus.open)), findsOneWidget);
    const host = (
      concertId: ticketPreviewConcertId,
      actorId: ticketPreviewActorId,
      role: TicketRole.organizer,
    );
    final pages = container.read(ticketPageRepositoryProvider);
    final created = await pages.find(host);
    expect(created, isNotNull);
    final close = find.byKey(const ValueKey('sales_close'));
    await tester.ensureVisible(close);
    await tester.pumpAndSettle();
    await tester.tap(close);
    await tester.pumpAndSettle();
    await captureSalesWidget(tester, 'entry-closed-dialog-320');
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppDialog),
            matching: find.byType(AppButton),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey(TicketSalesStatus.closed)),
      findsOneWidget,
    );
    await captureSalesWidget(tester, 'entry-closed-320');

    final preview = find.byKey(const ValueKey('sales_recreate_preview'));
    await tester.ensureVisible(preview);
    await tester.pumpAndSettle();
    await tester.tap(preview);
    await tester.pumpAndSettle();
    await captureSalesWidget(tester, 'entry-recreate-dialog-320');
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppDialog),
            matching: find.byType(AppButton),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(await pages.find(host), same(created));
    await captureSalesWidget(tester, 'entry-post-close-320');
    expect(find.byKey(TicketPageView.createKey), findsNothing);
    expect(
      find.byKey(const ValueKey(TicketSalesStatus.closed)),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byKey(TicketPageView.createKey), findsNothing);
    expect(
      find.byKey(const ValueKey(TicketSalesStatus.closed)),
      findsOneWidget,
    );
    expect(await pages.find(host), same(created));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final recreate in [false, true]) {
    testWidgets('열린 판매 확인창은 actor 전환과 함께 폐기된다 $recreate', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 844);
      addTearDown(tester.view.reset);
      const host = (
        concertId: ticketPreviewConcertId,
        actorId: ticketPreviewActorId,
        role: TicketRole.organizer,
      );
      final actor = ValueNotifier<TicketPageScope>(host);
      addTearDown(actor.dispose);
      final repository = TicketSalesRepository(now: () => settingsNow);
      final container = ProviderContainer(
        overrides: [
          ticketSettingsClockProvider.overrideWithValue(() => settingsNow),
          ticketSalesRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: RepaintBoundary(
            key: salesCaptureKey,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              home: TicketPreviewWorkspace(actorScope: actor),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _createPage(tester);
      final sales = tester.widget<TicketSalesSection>(
        find.byType(TicketSalesSection),
      );
      final schedule =
          sales.scope.source.readSchedule() ??
          (throw StateError('생성 후 저장 일정이 없어요.'));
      final pages = container.read(ticketPageRepositoryProvider);
      final page = await pages.find(host);
      final close = find.byKey(const ValueKey('sales_close'));
      await tester.ensureVisible(close);
      await tester.pumpAndSettle();
      await tester.tap(close);
      await tester.pumpAndSettle();
      if (recreate) {
        await tester.tap(
          find
              .descendant(
                of: find.byType(AppDialog),
                matching: find.byType(AppButton),
              )
              .last,
        );
        await tester.pumpAndSettle();
        final preview = find.byKey(const ValueKey('sales_recreate_preview'));
        await tester.ensureVisible(preview);
        await tester.pumpAndSettle();
        await tester.tap(preview);
        await tester.pumpAndSettle();
      }
      expect(find.byType(AppDialog), findsOneWidget);
      actor.value = (
        concertId: host.concertId,
        actorId: 'demo-member-a',
        role: TicketRole.member,
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppDialog), findsNothing);
      expect(find.byType(TicketSalesSection), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(TicketPageView.createdKey),
          matching: find.byType(AppNotice),
        ),
        findsOneWidget,
      );
      expect(
        repository.read(host, schedule),
        recreate ? TicketSalesStatus.closed : TicketSalesStatus.open,
      );
      expect(await pages.find(host), same(page));
      await captureSalesWidget(
        tester,
        recreate
            ? 'entry-actor-switch-recreate-320'
            : 'entry-actor-switch-close-320',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
