import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_deposit_confirmation.dart';
import 'package:highfive/features/ticketing/models/ticket_refund_detail.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_filter.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_scope.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_roster_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_deposit_providers.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_refund_action.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_preview_session_provider.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_settings_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_preview_session.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_refund_view_model.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_roster_view_model.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_management_preview.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_roster_section.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_applicant_row.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/app_selection_controls.dart';

import '../../roster_fixture.dart';
import '../../privacy_capture_fixture.dart';

typedef _Visit = ({
  TicketPreviewSession session,
  ProviderContainer actor,
  Route<void> route,
  NavigatorState navigator,
});

Future<_Visit> _mount(
  WidgetTester tester,
  int width, {
  bool push = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width.toDouble(), 932);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    RepaintBoundary(
      key: privacySurfaceKey,
      child: ProviderScope(
        overrides: [
          ticketSettingsClockProvider.overrideWithValue(
            () => DateTime(2026, 11, 28),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          debugShowCheckedModeBanner: false,
          home: push
              ? Scaffold(
                  body: Builder(
                    builder: (context) => Center(
                      child: TextButton(
                        key: const ValueKey('privacyLifecycle_launch'),
                        onPressed: () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const TicketManagementPreview(),
                          ),
                        ),
                        child: const Text('합성 티켓 미리보기 열기'),
                      ),
                    ),
                  ),
                )
              : const TicketManagementPreview(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (push) {
    await tester.tap(find.byKey(const ValueKey('privacyLifecycle_launch')));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const ValueKey('ticketActor_demo-host')));
  await tester.pumpAndSettle();
  final visit = ProviderScope.containerOf(
    tester.element(find.byKey(const ValueKey('ticketAccess_body'))),
  );
  final session = visit.read(ticketPreviewSessionProvider);
  session.settings.save(rosterSettingsDraft());
  await session.pages.create(session.pageScope);
  session.accountOwners.assign(session.scope, session.actorId);
  await tester.pumpAndSettle();
  final element = tester.element(find.byType(TicketManagementPreview));
  final actor = ProviderScope.containerOf(
    tester.element(find.byType(TicketRosterSection)),
  );
  return (
    session: session,
    actor: actor,
    route: ModalRoute.of<void>(element)!,
    navigator: Navigator.of(element),
  );
}

Future<void> _openRefund(
  WidgetTester tester,
  _Visit visit, {
  TicketRosterFilter filter = TicketRosterFilter.cancelled,
}) async {
  visit.actor
      .read(ticketRosterViewModelProvider(visit.session.scope).notifier)
      .setFilter(filter);
  await tester.pumpAndSettle();
  final control = find.byKey(
    const ValueKey('ticketRefund_open_demo-application-06'),
  );
  await tester.scrollUntilVisible(
    control,
    250,
    scrollable: find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .first,
  );
  await tester.pumpAndSettle();
  await tester.tap(control);
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('ticketRefund_detail')), findsOneWidget);
}

void main() {
  setUpAll(loadPrivacyFonts);
  for (final width in [320, 390]) {
    for (final loss in ['role', 'pop', 'replace', 'remove']) {
      testWidgets('종료 전 열린 상세는 $loss 직후 프레임 전부터 폐기된다: $width', (tester) async {
        final visit = await _mount(tester, width);
        final session = visit.session;
        final scope = session.scope;
        final access = session.roster;
        final rows = await access.load(scope);
        final labels = rows.map((row) => row.maskedLabel).toList();
        await _openRefund(tester, visit);
        final detail = visit.actor.read(ticketRefundViewModelProvider(scope))!;
        expect(detail.placeholder, TicketRefundPlaceholder.opaque);
        switch (loss) {
          case 'role':
            session.selectActor('demo-guest');
          case 'pop':
            visit.navigator.pop();
          case 'replace':
            visit.navigator.replace<void>(
              oldRoute: visit.route,
              newRoute: MaterialPageRoute<void>(
                builder: (_) =>
                    const Scaffold(body: Center(child: Text('합성 미리보기 종료'))),
              ),
            );
          case 'remove':
            visit.navigator.removeRoute(visit.route);
        }
        expect(rows.every((row) => !row.isReadable), isTrue);
        expect(detail.placeholder, isNull);
        await expectLater(
          access.confirmDeposit(scope, 'demo-application-02'),
          throwsA(isA<TicketDepositFailure>()),
        );
        await tester.pumpAndSettle();
        expect(find.byType(TicketApplicantRow), findsNothing);
        for (final label in labels) {
          expect(find.textContaining(label), findsNothing);
        }
        expect(find.byType(AppDialog), findsNothing);
        await capturePrivacyFrame(tester, '$loss-unexpired', width);
        await closeRosterFixtures(tester);
      });
    }

    testWidgets('부모 런타임과 원본의 기존 행은 경로 종료·재진입을 따라가지 않는다: $width', (
      tester,
    ) async {
      final visit = await _mount(tester, width);
      final root = ProviderScope.containerOf(
        tester.element(find.byType(TicketManagementPreview)),
      );
      final parentQuery = root.read(ticketRosterRepositoryProvider);
      final parentCommand = root.read(ticketDepositRepositoryProvider);
      final owner = root.read(ticketRosterStoreProvider);
      final scope = visit.session.scope;
      final rows = await owner.load(scope);
      expect(rows.every((row) => row.isReadable), isTrue);
      await expectLater(
        parentQuery.load(scope),
        throwsA(isA<TicketRosterFailure>()),
      );
      visit.navigator.pop();
      expect(rows.every((row) => !row.isReadable), isTrue);
      await expectLater(owner.load(scope), throwsA(isA<TicketRosterFailure>()));
      await expectLater(
        owner.confirmDeposit(scope, 'demo-application-02'),
        throwsA(isA<TicketDepositFailure>()),
      );
      await expectLater(
        parentCommand.confirmDeposit(scope, 'demo-application-02'),
        throwsA(isA<TicketDepositFailure>()),
      );
      await tester.pumpAndSettle();
      await capturePrivacyFrame(tester, 'parent-closed', width);
      await tester.tap(find.byKey(const ValueKey('privacyLifecycle_launch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ticketActor_demo-host')));
      await tester.pumpAndSettle();
      expect(await owner.load(scope), isNotEmpty);
      expect(rows.every((row) => !row.isReadable), isTrue);
      await expectLater(
        parentQuery.load(scope),
        throwsA(isA<TicketRosterFailure>()),
      );
      await expectLater(
        parentCommand.confirmDeposit(scope, 'demo-application-02'),
        throwsA(isA<TicketDepositFailure>()),
      );
      await closeRosterFixtures(tester);
    });

    testWidgets('상세를 연 행이 사라졌다 복구돼도 닫기는 이전 토큰을 반납한다: $width', (tester) async {
      final visit = await _mount(tester, width);
      await _openRefund(tester, visit, filter: TicketRosterFilter.all);
      final origin = tester.element(
        find.byWidgetPredicate(
          (widget) =>
              widget is TicketRefundAction &&
              widget.applicant.id == 'demo-application-06',
        ),
      );
      final provider = ticketRefundViewModelProvider(visit.session.scope);
      final a = visit.actor.read(provider)!;
      final vm = visit.actor.read(
        ticketRosterViewModelProvider(visit.session.scope).notifier,
      );
      vm.setSearch('no-synthetic-row');
      await tester.pumpAndSettle();
      expect(origin.mounted, isFalse);
      vm.setSearch('');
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
      expect(a.placeholder, isNull);
      expect(visit.actor.read(provider), isNull);
      await _openRefund(tester, visit);
      final b = visit.actor.read(provider)!;
      expect(identical(a, b), isFalse);
      expect(b.placeholder, TicketRefundPlaceholder.opaque);
      await capturePrivacyFrame(tester, 'row-reopened', width);
      await tester.tap(
        find
            .descendant(
              of: find.byType(AppDialog),
              matching: find.byType(AppButton),
            )
            .last,
      );
      await tester.pumpAndSettle();
      expect(b.placeholder, isNull);
      await closeRosterFixtures(tester);
    });

    testWidgets('연속 열기는 한 상세만 만들고 닫기는 그 토큰에만 적용된다: $width', (tester) async {
      final visit = await _mount(tester, width);
      await _openRefund(tester, visit);
      final provider = ticketRefundViewModelProvider(visit.session.scope);
      final a = visit.actor.read(provider)!;
      final callback = tester
          .widget<AppButton>(
            find.byKey(const ValueKey('ticketRefund_open_demo-application-06')),
          )
          .onPressed!;
      callback();
      callback();
      await tester.pumpAndSettle();
      expect(find.byType(AppDialog), findsOneWidget);
      expect(identical(visit.actor.read(provider), a), isTrue);
      await capturePrivacyFrame(tester, 'single-detail', width);
      await tester.tap(
        find
            .descendant(
              of: find.byType(AppDialog),
              matching: find.byType(AppButton),
            )
            .last,
      );
      await tester.pumpAndSettle();
      expect(a.placeholder, isNull);
      callback();
      await tester.pumpAndSettle();
      final b = visit.actor.read(provider)!;
      expect(identical(a, b), isFalse);
      visit.actor.read(provider.notifier).close(a);
      expect(b.placeholder, TicketRefundPlaceholder.opaque);
      await tester.tap(
        find
            .descendant(
              of: find.byType(AppDialog),
              matching: find.byType(AppButton),
            )
            .last,
      );
      await tester.pumpAndSettle();
      expect(b.placeholder, isNull);
      await closeRosterFixtures(tester);
    });

    testWidgets('단일 본문 상세를 닫아도 잘못된 뒤로 가기가 생기지 않는다: $width', (tester) async {
      final visit = await _mount(tester, width, push: false);
      expect(find.byTooltip('뒤로가기'), findsNothing);
      await _openRefund(tester, visit);
      visit.session.accountOwners.revoke(visit.session.scope);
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
      expect(find.byTooltip('뒤로가기'), findsNothing);
      expect(find.byType(TicketRosterSection), findsOneWidget);
      expect(visit.navigator.canPop(), isFalse);
      await capturePrivacyFrame(tester, 'nonowner-root', width);
      await closeRosterFixtures(tester);
    });

    testWidgets('담당자 왕복 후 이전 단건·일괄·환불·취소 콜백은 실행되지 않는다: $width', (tester) async {
      final visit = await _mount(tester, width);
      final session = visit.session;
      final scope = session.scope;
      final single = tester
          .widget<AppButton>(
            find.byKey(
              const ValueKey('ticketDeposit_confirm_demo-application-02'),
            ),
          )
          .onPressed!;
      tester
          .widget<AppCheckbox>(
            find.byKey(
              const ValueKey('ticketDeposit_select_demo-application-02'),
            ),
          )
          .onChanged!(true);
      await tester.pump();
      final bulk = tester
          .widget<AppButton>(
            find.byKey(const ValueKey('ticketDeposit_confirmSelected')),
          )
          .onPressed!;
      final refund = tester
          .widget<AppButton>(
            find.byKey(const ValueKey('ticketRefund_open_demo-application-06')),
          )
          .onPressed!;
      final reversal = tester
          .widget<AppButton>(
            find.byKey(
              const ValueKey(
                'ticketReversal_returnToPending_demo-application-03',
              ),
            ),
          )
          .onPressed!;
      session.accountOwners.revoke(scope);
      session.accountOwners.assign(scope, scope.actorId);
      single();
      bulk();
      refund();
      reversal();
      await tester.pumpAndSettle();
      expect(find.byType(AppDialog), findsNothing);
      final rows = await session.roster.load(scope);
      expect(
        rows.singleWhere((r) => r.id == 'demo-application-02').status,
        TicketApplicationStatus.pending,
      );
      expect(
        rows.singleWhere((r) => r.id == 'demo-application-03').status,
        TicketApplicationStatus.confirmed,
      );
      expect(
        rows.singleWhere((r) => r.id == 'demo-application-06').cancellation,
        TicketCancellationStatus.refundRequired,
      );
      await capturePrivacyFrame(tester, 'owner-return', width);
      await closeRosterFixtures(tester);
    });

    testWidgets('이미 열린 취소 확인도 담당자 왕복 후 원본을 바꾸지 않는다: $width', (tester) async {
      final visit = await _mount(tester, width);
      final button = find.byKey(
        const ValueKey('ticketReversal_returnToPending_demo-application-03'),
      );
      await tester.scrollUntilVisible(
        button,
        250,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      final scope = visit.session.scope;
      visit.session.accountOwners.revoke(scope);
      visit.session.accountOwners.assign(scope, scope.actorId);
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
      final rows = await visit.session.roster.load(scope);
      expect(
        rows.singleWhere((r) => r.id == 'demo-application-03').status,
        TicketApplicationStatus.confirmed,
      );
      await capturePrivacyFrame(tester, 'confirmation-return', width);
      await closeRosterFixtures(tester);
    });
  }
}
