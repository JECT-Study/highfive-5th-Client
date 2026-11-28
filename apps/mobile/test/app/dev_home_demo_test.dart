import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/dev_home_demo.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/auth/models/next_step.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/entry/presentation/providers/entry_providers.dart';
import 'package:highfive/features/entry/presentation/views/entry_demo_view.dart';
import 'package:highfive/features/entry/presentation/views/onsite_application_view.dart';
import 'package:highfive/features/home/models/home_show_phase.dart';
import 'package:highfive/features/home/presentation/widgets/home_concert_card.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/home/home_show_card.dart';

class _Session extends SessionViewModel {
  _Session(this.initial);
  final Session? initial;

  @override
  Future<Session?> build() async => initial;

  void change(Session? next) => state = AsyncData(next);
}

Finder keyed(String key) => find.byKey(ValueKey(key));

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> keyTap(WidgetTester tester, String key) => tap(tester, keyed(key));

Finder homeActions() => find.descendant(
  of: find.byType(HomeConcertCard),
  matching: find.byType(AppButton),
);

HomeShowCard card(WidgetTester tester) =>
    tester.widget<HomeShowCard>(find.byType(HomeShowCard));

Future<ProviderContainer> start(
  WidgetTester tester, {
  Flavor flavor = Flavor.dev,
  Session? session,
  String location = AppRoutes.devHome,
}) async {
  final container = ProviderContainer(
    overrides: [
      appEnvProvider.overrideWithValue(AppEnv.forFlavorName(flavor.name)),
      sessionProvider.overrideWith(() => _Session(session)),
    ],
  );
  addTearDown(container.dispose);
  await container.read(sessionProvider.future);
  final router = container.read(routerProvider)..go(location);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> rowAction(WidgetTester tester) => tap(
  tester,
  find.descendant(
    of: keyed('onsite_row_demo-onsite-1'),
    matching: find.byType(AppButton),
  ),
);

void main() {
  testWidgets('320 폭에서 네 카드 상태와 빈 일정 및 KST 날짜 전환을 표시한다', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await start(tester);
    await keyTap(tester, 'entry_dev_cases_toggle');
    for (final phase in HomeShowPhase.values) {
      await keyTap(tester, 'home_case_${phase.name}');
      final shown = card(tester);
      expect(shown.key, ValueKey('home_card_${phase.name}'));
      if (phase == HomeShowPhase.beforeSales) {
        expect(shown.bands, hasLength(2));
        expect(shown.stats, isEmpty);
      } else if (phase == HomeShowPhase.selling) {
        expect(shown.stats.map((s) => s.value), ['3건', '1건', '11.28 리허설']);
      } else {
        expect(shown.stats.map((s) => s.value), ['0명', '3명']);
        expect(shown.onPrimaryPressed, isNotNull);
        expect(
          shown.onSecondaryPressed == null,
          phase == HomeShowPhase.dayClosed,
        );
      }
      expect(tester.takeException(), isNull);
    }
    await keyTap(tester, 'home_case_selling');
    await keyTap(tester, 'home_empty_schedule');
    expect(card(tester).stats.last.value, '일정 없음');
    await keyTap(tester, 'home_case_midnight');
    expect(card(tester).type, HomeShowCardType.dDay);
    expect(tester.takeException(), isNull);
  });

  for (final flavor in Flavor.values) {
    testWidgets('$flavor 일반 홈은 인증을 유지하고 합성 카드는 dev 홈에만 나타난다', (tester) async {
      final container = await start(
        tester,
        flavor: flavor,
        session: const Session(accessToken: 'synthetic-home'),
        location: AppRoutes.home,
      );
      expect(
        find.byType(HomeConcertCard),
        flavor == Flavor.dev ? findsOneWidget : findsNothing,
      );
      container.read(routerProvider).go(AppRoutes.devHome);
      await tester.pumpAndSettle();
      expect(
        find.byType(DevHomeDemo),
        flavor == Flavor.dev ? findsOneWidget : findsNothing,
      );
      expect(
        sessionRedirect(
          const AsyncData<Session?>(null),
          AppRoutes.home,
          allowDevEntry: flavor == Flavor.dev,
        ),
        AppRoutes.login,
      );
    });
  }

  for (final session in const <Session?>[
    null,
    Session(accessToken: 'synthetic-terms', nextStep: NextStep.terms),
  ]) {
    testWidgets('dev 홈 프리뷰는 ${session?.nextStep}에서도 열리지만 일반 홈은 로그인으로 이동한다', (
      tester,
    ) async {
      final container = await start(tester, session: session);
      expect(find.byType(HomeConcertCard), findsOneWidget);
      expect(
        sessionRedirect(
          AsyncData<Session?>(session),
          AppRoutes.home,
          allowDevEntry: true,
        ),
        AppRoutes.login,
      );
      // 약관 화면은 서버 목록을 읽으므로 이 테스트에서 진입하지 않는다.
      if (session == null) {
        container.read(routerProvider).go(AppRoutes.home);
        await tester.pumpAndSettle();
        expect(find.byType(HomeConcertCard), findsNothing);
        expect(
          container
              .read(routerProvider)
              .routeInformationProvider
              .value
              .uri
              .path,
          AppRoutes.login,
        );
      }
    });
  }

  testWidgets('홈 → 현장 접수 → 모의 입금 → 한 매 입장 → 홈은 같은 원장의 집계를 한 번 반영한다', (
    tester,
  ) async {
    await start(
      tester,
      session: const Session(accessToken: 'synthetic-home'),
      location: AppRoutes.home,
    );
    await tap(tester, homeActions().first);
    expect(keyed('onsite_qr_placeholder'), findsOneWidget);
    final scoped = ProviderScope.containerOf(
      tester.element(find.byType(OnsiteApplicationView)),
    );
    final repository = scoped.read(entryRepositoryProvider);
    expect(repository.applicationTotals(repository.scope)!.applications, 3);
    await keyTap(tester, 'onsite_create_pending');
    await rowAction(tester);
    final staleDeposit = tester
        .widget<AppButton>(keyed('onsite_confirm_deposit'))
        .onPressed!;
    await keyTap(tester, 'onsite_confirm_deposit');
    staleDeposit();
    await tester.pumpAndSettle();
    expect(repository.totals(repository.scope)!.entered, 0);
    await rowAction(tester);
    final staleEntry = tester
        .widget<AppButton>(keyed('entry_confirm'))
        .onPressed!;
    await keyTap(tester, 'entry_confirm');
    staleEntry();
    await tester.pumpAndSettle();
    await keyTap(tester, 'entry_search_back');
    await keyTap(tester, 'entry_back');
    expect(card(tester).stats.map((s) => s.value), ['1명', '5명']);
    await keyTap(tester, 'entry_dev_cases_toggle');
    await keyTap(tester, 'home_case_selling');
    expect(card(tester).stats.map((s) => s.value), ['4건', '1건', '11.28 리허설']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('판매 마감은 오래된 신청 콜백을 거절하고 기존 티켓 입장은 유지한다', (tester) async {
    await start(tester);
    final staleApplication = card(tester).onSecondaryPressed!;
    await keyTap(tester, 'entry_dev_cases_toggle');
    await keyTap(tester, 'home_case_dayClosed');
    staleApplication();
    await tester.pumpAndSettle();
    expect(find.byType(OnsiteApplicationView), findsNothing);
    expect(card(tester).onSecondaryPressed, isNull);
    await tap(tester, homeActions().last);
    await keyTap(tester, 'entry_case_guest_1');
    await keyTap(tester, 'entry_confirm');
    await keyTap(tester, 'entry_back');
    expect(card(tester).stats.map((s) => s.value), ['1명', '3명']);
  });

  testWidgets('과거 목록의 이동 콜백은 새 신청 표식을 벗어나거나 검색으로 바꾸지 않는다', (tester) async {
    await start(tester);
    await tap(tester, homeActions().first);
    await keyTap(tester, 'onsite_close_sheet');
    final previous = tester.widget<OnsiteApplicationView>(
      find.byType(OnsiteApplicationView),
    );
    await keyTap(tester, 'onsite_open_sheet');

    previous.onBack();
    previous.onLookup();
    await tester.pumpAndSettle();

    expect(keyed('onsite_application_sheet'), findsOneWidget);
    expect(find.byType(HomeConcertCard), findsNothing);
    expect(find.byType(EntryDemoView), findsNothing);
    await keyTap(tester, 'onsite_close_sheet');
    await keyTap(tester, 'onsite_back');
    expect(card(tester).stats.map((s) => s.value), ['0명', '3명']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('권한 변경은 집계와 과거 콜백을 폐기하며 입금과 입장 권한을 구별한다', (tester) async {
    await start(tester);
    final staleEntry = card(tester).onPrimaryPressed!;
    await keyTap(tester, 'entry_dev_cases_toggle');
    await keyTap(tester, 'home_actor_demo-deposit-only');
    staleEntry();
    await tester.pumpAndSettle();
    expect(card(tester).stats, isEmpty);
    expect(card(tester).onPrimaryPressed, isNull);
    expect(card(tester).onSecondaryPressed, isNotNull);
    await keyTap(tester, 'home_actor_demo-denied');
    expect(card(tester).stats, isEmpty);
    expect(card(tester).onSecondaryPressed, isNull);
    await keyTap(tester, 'home_other_concert');
    expect(card(tester).stats, isEmpty);
    expect(find.byType(EntryDemoView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('외부 권한 회수는 렌더 전의 홈 콜백도 거절하고 집계를 지운다', (tester) async {
    await start(tester);
    final staleApplication = card(tester).onSecondaryPressed!;
    final staleEntry = card(tester).onPrimaryPressed!;
    final scoped = ProviderScope.containerOf(
      tester.element(find.byType(HomeConcertCard)),
    );
    final repository = scoped.read(entryRepositoryProvider);

    repository.revokeOperator(repository.scope);
    staleApplication();
    staleEntry();
    await tester.pump();

    expect(card(tester).stats, isEmpty);
    expect(card(tester).onPrimaryPressed, isNull);
    expect(card(tester).onSecondaryPressed, isNull);
    expect(find.byType(OnsiteApplicationView), findsNothing);
    expect(find.byType(EntryDemoView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('별도 프리뷰 경로와 인증 세션은 홈 원장을 공유하지 않는다', (tester) async {
    final container = await start(
      tester,
      session: const Session(accessToken: 'synthetic-home'),
      location: AppRoutes.home,
    );
    await tap(tester, homeActions().last);
    await keyTap(tester, 'entry_case_guest_1');
    await keyTap(tester, 'entry_confirm');
    final scoped = ProviderScope.containerOf(
      tester.element(find.byType(EntryDemoView)),
    );
    final oldRepository = scoped.read(entryRepositoryProvider);
    final oldScope = oldRepository.scope;
    await keyTap(tester, 'entry_back');
    final router = container.read(routerProvider);
    router.push(AppRoutes.devHome);
    await tester.pumpAndSettle();
    expect(card(tester).stats.map((s) => s.value), ['0명', '3명']);
    router.pop();
    await tester.pumpAndSettle();
    expect(card(tester).stats.map((s) => s.value), ['1명', '3명']);
    router.push(AppRoutes.devEntry);
    await tester.pumpAndSettle();
    final independent = ProviderScope.containerOf(
      tester.element(find.byType(EntryDemoView)),
    ).read(entryRepositoryProvider);
    expect(independent.totals(independent.scope)!.entered, 0);
    router.pop();
    await tester.pumpAndSettle();
    expect(card(tester).stats.map((s) => s.value), ['1명', '3명']);
    final stale = card(tester).onPrimaryPressed!;
    (container.read(sessionProvider.notifier) as _Session).change(
      const Session(accessToken: 'synthetic-other'),
    );
    // 렌더 전에도 이전 원장의 명령은 거절한다.
    expect(oldRepository.totals(oldScope), isNull);
    stale();
    await tester.pumpAndSettle();
    expect(card(tester).stats.map((s) => s.value), ['0명', '3명']);
    expect(find.byType(EntryDemoView), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
