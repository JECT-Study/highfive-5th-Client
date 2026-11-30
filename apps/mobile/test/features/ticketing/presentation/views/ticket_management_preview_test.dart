import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_preview_session.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/models/ticket_settings.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_account_owner_view_model.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_preview_session_provider.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_page_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_settings_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_page_view_model.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_management_preview.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_page_view.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_sales_section.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_settings_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_selection_controls.dart';

const _captureKey = ValueKey('ticketRole_capture');

Future<void> _select(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(ValueKey('ticketActor_$id')));
  await tester.pumpAndSettle();
}

Future<void> _mount(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ticketSettingsClockProvider.overrideWithValue(
          () => DateTime(2026, 11, 28),
        ),
      ],
      child: RepaintBoundary(
        key: _captureKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: const TicketManagementPreview(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

ProviderContainer _container(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byKey(const ValueKey('ticketAccess_body'))),
  listen: false,
);

Future<TicketPreviewSession> _preparePage(WidgetTester tester) async {
  await _select(tester, 'demo-host');
  final container = _container(tester);
  final session = container.read(ticketPreviewSessionProvider);
  session.settings.save(
    TicketSettingsDraft(
      price: '10000',
      capacity: '100',
      account: TicketDemoAccount.sample,
      contact: TicketDemoContact.sample,
      performanceStartsAt: DateTime(2027, 1, 12, 19),
      performanceEndsAt: DateTime(2027, 1, 12, 21),
      registrationClosesAt: DateTime(2027, 1, 12, 18),
      refundClosesAt: DateTime(2027, 1, 12, 17),
      refundPolicy: '합성 공연 환불 규정',
    ),
  );
  await session.pages.create(session.pageScope);
  await tester.pumpAndSettle();
  return session;
}

Future<void> _capture(WidgetTester tester, String name) async {
  final directory = Platform.environment['JECT164_EVIDENCE_DIR'];
  if (directory == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_captureKey),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(directory).create(recursive: true);
    await File('$directory/$name.png').writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final loader = FontLoader('Pretendard');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      loader.addFont(
        rootBundle.load('assets/fonts/pretendard/Pretendard-$weight.otf'),
      );
    }
    await loader.load();
  });

  testWidgets('중첩 scope는 공연 데이터를 공유하고 VM 수명을 분리한다', (tester) async {
    await _mount(tester);
    const host = (concertId: ticketPreviewConcertId, actorId: 'demo-host');
    final parent = ProviderScope.containerOf(
      tester.element(find.byType(TicketManagementPreview)),
      listen: false,
    );
    final subscription = parent.listen(
      ticketAccountOwnerProvider(host),
      (_, _) {},
    );
    addTearDown(subscription.close);
    const hostPage = (
      concertId: ticketPreviewConcertId,
      actorId: 'demo-host',
      role: TicketRole.organizer,
    );
    final pageSubscription = parent.listen(
      ticketPageViewModelProvider(hostPage),
      (_, _) {},
    );
    addTearDown(pageSubscription.close);
    final session = await _preparePage(tester);
    final child = _container(tester);
    expect(child.read(ticketPageRepositoryProvider), same(session.pages));
    expect(
      child.read(ticketAccountOwnerProvider(host).notifier),
      isNot(same(parent.read(ticketAccountOwnerProvider(host).notifier))),
    );
    expect(
      child.read(ticketPageViewModelProvider(hostPage).notifier),
      isNot(same(parent.read(ticketPageViewModelProvider(hostPage).notifier))),
    );
    await _openOwnerPicker(tester);
    await tester.tap(
      find.byKey(const ValueKey('accountOwner_choice_demo-member-a')),
    );
    await tester.pumpAndSettle();
    await _confirmAssignment(tester);

    expect(
      session.accountOwners.read(session.scope).owner?.id,
      'demo-member-a',
    );
    expect(
      parent.read(ticketAccountOwnerProvider(host)).snapshot.owner?.id,
      'demo-member-a',
    );
    await _select(tester, 'demo-member-a');
    expect(
      find.byKey(const ValueKey('ticketAccess_onlineDeposit')),
      findsOneWidget,
    );

    await _select(tester, 'demo-host');
    await _openOwnerPicker(tester);
    await tester.tap(find.byKey(const ValueKey('accountOwner_revoke')));
    await tester.pumpAndSettle();
    expect(session.accountOwners.read(session.scope).owner, isNull);
    await _select(tester, 'demo-member-a');
    expect(
      find.byKey(const ValueKey('ticketAccess_onlineDeposit')),
      findsNothing,
    );
    expect(
      parent.read(ticketAccountOwnerProvider(host)).snapshot.owner,
      isNull,
    );
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('폭 $width 역할 전환은 최소 기능만 표시하고 주최자 복귀 시 판매 시계를 보존한다', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 844);
      addTearDown(tester.view.reset);
      await _mount(tester);
      expect(find.byKey(const ValueKey('ticketAccess_denied')), findsOneWidget);
      expect(find.byType(TicketPageView), findsNothing);
      expect(find.byKey(const ValueKey('ticketSharing_open')), findsNothing);
      await _capture(tester, 'outsider-${width.toInt()}');
      final session = await _preparePage(tester);
      session.sales.change(
        session.pageScope,
        session.operationalSchedule,
        TicketSalesAction.pause,
      );
      await _select(tester, 'demo-member-b');
      await _select(tester, 'demo-host');
      expect(
        find.byKey(const ValueKey(TicketSalesStatus.paused)),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('ticketSharing_open')), findsOneWidget);
      expect(find.byType(TicketSalesSection), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ticketAccess_onlineDeposit')),
        findsNothing,
      );
      await _capture(tester, 'organizer-${width.toInt()}');

      await _openOwnerPicker(tester);
      await tester.tap(
        find.byKey(const ValueKey('accountOwner_choice_demo-member-a')),
      );
      await tester.pumpAndSettle();
      await _confirmAssignment(tester);
      await _select(tester, 'demo-member-a');
      expect(
        find.byKey(const ValueKey('ticketAccess_onlineDeposit')),
        findsOneWidget,
      );
      expect(find.byType(TicketSalesSection), findsNothing);
      expect(find.byKey(const ValueKey('ticketSharing_open')), findsNothing);
      expect(find.byKey(TicketPageView.createKey), findsNothing);
      expect(
        find.byKey(const ValueKey('ticketAccess_manageOwner')),
        findsNothing,
      );
      await _capture(tester, 'account-owner-${width.toInt()}');

      await _select(tester, 'demo-member-b');
      expect(
        find.byKey(const ValueKey('ticketAccess_onlineDeposit')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('ticketAccess_memberSummary')),
        findsOneWidget,
      );
      expect(find.byType(TicketSalesSection), findsNothing);
      expect(find.byKey(const ValueKey('ticketSharing_open')), findsNothing);
      await _capture(tester, 'member-${width.toInt()}');

      await _select(tester, 'demo-host');
      expect(find.byKey(TicketPageView.createdKey), findsOneWidget);
      expect(
        session.operationalSchedule.registrationClosesAt,
        DateTime(2027, 1, 12, 18),
      );
      expect(
        find.byKey(const ValueKey(TicketSalesStatus.paused)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await _capture(tester, 'returned-host-${width.toInt()}');
    });
  }

  testWidgets('실제 공유 Entry는 왕복 전환 후 이전 진입을 열지 않는다', (tester) async {
    await _mount(tester);
    final session = await _preparePage(tester);
    final button = find.byKey(const ValueKey('ticketSharing_open'));
    final open = tester.widget<AppButton>(button).onPressed!;
    final navigator = Navigator.of(tester.element(button));
    expect(navigator.canPop(), isFalse);

    session.selectActor('demo-member-a');
    session.selectActor('demo-host');
    open();
    await tester.idle();
    final openedBeforePaint = navigator.canPop();
    await tester.pumpAndSettle();

    expect(openedBeforePaint, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('행위자 변경 직후 repaint 전 해제도 이전 구독에 권한을 남기지 않는다', (tester) async {
    await _mount(tester);
    final session = await _preparePage(tester);
    session.accountOwners.assign(session.scope, 'demo-member-a');
    await _select(tester, 'demo-member-a');
    expect(
      find.byKey(const ValueKey('ticketAccess_onlineDeposit')),
      findsOneWidget,
    );
    final previous = session.scope;

    session.selectActor('demo-host');
    session.accountOwners.revoke(session.scope);
    expect(
      () => session.requireOnlineDepositActor(previous),
      throwsA(isA<TicketPreviewAccessDenied>()),
    );
    await tester.pumpAndSettle();
    await _select(tester, 'demo-member-a');

    expect(
      find.byKey(const ValueKey('ticketAccess_onlineDeposit')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('해제 후 이전 계좌 담당자에게 온라인 입금 기능이 남지 않는다', (tester) async {
    await _mount(tester);
    final session = await _preparePage(tester);
    session.accountOwners.assign(session.scope, 'demo-member-a');
    await _select(tester, 'demo-member-a');
    expect(
      find.byKey(const ValueKey('ticketAccess_onlineDeposit')),
      findsOneWidget,
    );
    await _select(tester, 'demo-host');
    await _openOwnerPicker(tester);
    await tester.tap(find.byKey(const ValueKey('accountOwner_revoke')));
    await tester.pumpAndSettle();

    await _select(tester, 'demo-member-a');

    expect(
      find.byKey(const ValueKey('ticketAccess_onlineDeposit')),
      findsNothing,
    );
    expect(
      () => session.requireOnlineDepositActor(session.scope),
      throwsA(isA<TicketPreviewAccessDenied>()),
    );
  });

  testWidgets('행위자 변경 직후 이전 관리 진입을 열지 않는다', (tester) async {
    await _mount(tester);
    final session = await _preparePage(tester);
    final open = tester.widget<AppButton>(
      find.byKey(const ValueKey('ticketAccess_manageOwner')),
    );
    final navigator = Navigator.of(
      tester.element(find.byKey(const ValueKey('ticketAccess_manageOwner'))),
    );
    expect(navigator.canPop(), isFalse);

    session.selectActor('demo-member-a');
    open.onPressed!();
    await tester.idle();
    final openedBeforePaint = navigator.canPop();
    await tester.pumpAndSettle();

    expect(openedBeforePaint, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('누른 관리 버튼은 왕복 전환 후 손을 떼도 경로를 열지 않는다', (tester) async {
    await _mount(tester);
    final session = await _preparePage(tester);
    final button = find.byKey(const ValueKey('ticketAccess_manageOwner'));
    final navigator = Navigator.of(tester.element(button));
    final gesture = await tester.startGesture(tester.getCenter(button));

    session.selectActor('demo-member-a');
    session.selectActor('demo-host');
    await gesture.up();
    await tester.idle();
    final openedBeforePaint = navigator.canPop();
    await tester.pumpAndSettle();

    expect(openedBeforePaint, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('시스템 뒤로가기는 관리와 설정 공유의 내부 경로부터 닫는다', (tester) async {
    await _mount(tester);
    await _select(tester, 'demo-host');
    await tester.tap(find.byKey(TicketPageView.createKey));
    await tester.pumpAndSettle();
    expect(find.byType(TicketSettingsSection), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(TicketSettingsSection), findsNothing);
    expect(find.byKey(TicketPageView.createKey), findsOneWidget);
    await _preparePage(tester);
    await tester.tap(find.byKey(const ValueKey('ticketAccess_manageOwner')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('accountOwner_change')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('accountOwner_change')), findsNothing);
    expect(
      find.byKey(const ValueKey('ticketAccess_manageOwner')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('ticketSharing_open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ticketSharing_open')), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ticketSharing_open')), findsOneWidget);
    expect(find.byKey(const ValueKey('ticketActor_demo-host')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('행위자 왕복 전환은 이전 해제 명령을 실행하지 않는다', (tester) async {
    await _mount(tester);
    final session = await _preparePage(tester);
    session.accountOwners.assign(session.scope, 'demo-member-a');
    await _openOwnerPicker(tester);
    final revoke = tester.widget<AppButton>(
      find.byKey(const ValueKey('accountOwner_revoke')),
    );

    session.selectActor('demo-member-a');
    session.selectActor('demo-host');
    revoke.onPressed!();
    await tester.idle();
    final ownerBeforePaint = session.accountOwners
        .read(session.scope)
        .owner
        ?.id;
    await tester.pumpAndSettle();

    expect(ownerBeforePaint, 'demo-member-a');
    expect(tester.takeException(), isNull);
  });

  testWidgets('행위자 왕복 전환은 이전 확인 결과를 실행하지 않는다', (tester) async {
    await _mount(tester);
    final session = await _preparePage(tester);
    await _openOwnerPicker(tester);
    await tester.tap(
      find.byKey(const ValueKey('accountOwner_choice_demo-member-a')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('accountOwner_assign')));
    await tester.pumpAndSettle();
    final confirm = tester.widget<AppButton>(
      find.byKey(const ValueKey('accountOwner_confirm')),
    );

    session.selectActor('demo-member-a');
    session.selectActor('demo-host');
    confirm.onPressed!();
    await tester.idle();
    final ownerBeforePaint = session.accountOwners.read(session.scope).owner;
    await tester.pumpAndSettle();

    expect(ownerBeforePaint, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('행위자 전환은 이전 화면의 미저장 선택과 하위 경로를 비운다', (tester) async {
    await _mount(tester);
    await _select(tester, 'demo-host');
    await _openOwnerPicker(tester);
    await tester.tap(
      find.byKey(const ValueKey('accountOwner_team_demo-team-b')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('accountOwner_choice_demo-member-b')),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<AppRadio>(find.byType(AppRadio))
          .where((radio) => radio.selected),
      hasLength(1),
    );
    await _select(tester, 'demo-guest');
    expect(find.byType(AppRadio), findsNothing);
    await _select(tester, 'demo-host');
    expect(find.byType(AppRadio), findsNothing);

    await _openOwnerPicker(tester);

    expect(find.byType(AppRadio), findsWidgets);
    expect(
      tester
          .widget<AppButton>(find.byKey(const ValueKey('accountOwner_assign')))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widgetList<AppRadio>(find.byType(AppRadio))
          .where((radio) => radio.selected),
      isEmpty,
    );
  });
}

Future<void> _openOwnerPicker(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('ticketAccess_manageOwner')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('accountOwner_change')));
  await tester.pumpAndSettle();
}

Future<void> _confirmAssignment(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('accountOwner_assign')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('accountOwner_confirm')));
  await tester.pumpAndSettle();
}
