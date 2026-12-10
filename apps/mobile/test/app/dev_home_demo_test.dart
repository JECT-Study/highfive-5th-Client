import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/dev_home_demo.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/live_home_operations_section.dart';
import 'package:highfive/app/main_shell.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/auth/models/next_step.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/dev_gallery/presentation/views/widget_gallery_view.dart';
import 'package:highfive/features/entry/models/entry_ticket.dart';
import 'package:highfive/features/entry/models/onsite_application.dart';
import 'package:highfive/features/entry/presentation/providers/entry_providers.dart';
import 'package:highfive/features/entry/presentation/view_models/entry_view_model.dart';
import 'package:highfive/features/entry/presentation/view_models/onsite_application_view_model.dart';
import 'package:highfive/features/entry/presentation/views/entry_demo_view.dart';
import 'package:highfive/features/entry/presentation/views/onsite_application_view.dart';
import 'package:highfive/features/home/models/home_show_phase.dart';
import 'package:highfive/features/home/presentation/providers/home_providers.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_my_concerts_repository.dart';
import 'package:highfive/features/performances/presentation/providers/my_concerts_providers.dart';
import 'package:highfive/features/home/presentation/widgets/home_concert_card.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_bottom_nav_bar.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/home/home_show_card.dart';

import '../features/recruitments/fake_recruit_post_list_repository.dart';

import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';

class _Session extends SessionViewModel {
  _Session(this.initial);
  final Session? initial;

  @override
  Future<Session?> build() async => initial;

  void change(Session? next) => state = AsyncData(next);
}

Finder keyed(String key) => find.byKey(ValueKey(key));

Future<void> tap(WidgetTester tester, Finder target) async {
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
  await tester.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> keyTap(WidgetTester tester, String key) => tap(tester, keyed(key));

Finder shellTab(int index) => find.descendant(
  of: find.byType(AppBottomNavBar),
  matching: find.text(MainShell.tabs[index].label),
);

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
  bool useConcertMock = true,
  String location = AppRoutes.devHome,
}) async {
  final container = ProviderContainer(
    overrides: [
      appEnvProvider.overrideWithValue(
        AppEnv(
          flavor: flavor,
          concertMockEnabled: useConcertMock,
          apiBaseUrl: '',
          kakaoNativeAppKey: '',
          googleIosClientId: '',
          googleServerClientId: '',
        ),
      ),
      myConcertsRepositoryProvider.overrideWithValue(
        FakeMyConcertsRepository(FakeConcertRepository(), concertIds: const []),
      ),
      homeRecruitPostRepositoryProvider.overrideWithValue(
        FakeRecruitPostListRepository(),
      ),
      sessionExpiryProvider.overrideWithValue(SessionExpiry()),
      sessionProvider.overrideWith(() => _Session(session)),
      recruitPostListRepositoryProvider.overrideWithValue(
        FakeRecruitPostListRepository(),
      ),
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
  for (final pushed in [false, true]) {
    testWidgets(
      '${pushed ? 'push한' : '직접 진입한'} 홈 프리뷰는 predictive pop 정책에 따라 갤러리로 한 번만 돌아간다',
      (tester) async {
        final container = await start(
          tester,
          location: pushed ? AppRoutes.devEntry : AppRoutes.devHome,
        );
        final router = container.read(routerProvider);
        if (pushed) {
          router.push(AppRoutes.devWidgets);
          await tester.pumpAndSettle();
          await keyTap(tester, 'home_demo_link');
        }
        final route = ModalRoute.of(
          tester.element(find.byType(HomeConcertCard)),
        )!;
        expect(
          route.popDisposition,
          pushed ? RoutePopDisposition.pop : RoutePopDisposition.doNotPop,
        );

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        expect(find.byType(WidgetGalleryView), findsOneWidget);
        expect(find.byType(HomeConcertCard), findsNothing);
        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          AppRoutes.devWidgets,
        );
        if (pushed) {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byType(EntryDemoView), findsOneWidget);
          expect(find.byType(WidgetGalleryView), findsNothing);
        } else {
          expect(router.canPop(), isFalse);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final fromEntry in [false, true]) {
    for (final systemBack in [false, true]) {
      testWidgets(
        '${fromEntry ? '입장 대기' : '홈'}에서 연 현장 목록은 ${systemBack ? '시스템' : '화면'} 뒤로가기로 원점에 복귀한다',
        (tester) async {
          await start(tester);
          if (fromEntry) {
            await tap(tester, homeActions().last);
            await keyTap(tester, 'entry_case_guest_1');
            await keyTap(tester, 'entry_close_result');
            await keyTap(tester, 'entry_onsite_application');
            await keyTap(tester, 'onsite_open_sheet');
          } else {
            await tap(tester, homeActions().first);
          }
          await keyTap(tester, 'onsite_create_pending');
          final scoped = ProviderScope.containerOf(
            tester.element(find.byType(OnsiteApplicationView)),
          );
          final repository = scoped.read(entryRepositoryProvider);
          await rowAction(tester);
          for (var step = 0; step < 2; step++) {
            if (systemBack) {
              await tester.binding.handlePopRoute();
              await tester.pumpAndSettle();
            } else {
              await keyTap(tester, 'onsite_back');
            }
            if (step == 0) {
              expect(keyed('onsite_transfer_review'), findsNothing);
              expect(keyed('onsite_page'), findsOneWidget);
            }
          }

          expect(
            fromEntry ? keyed('entry_scan') : find.byType(HomeConcertCard),
            findsOneWidget,
          );
          expect(find.byType(OnsiteApplicationView), findsNothing);
          expect(scoped.read(entryRepositoryProvider), same(repository));
          expect(scoped.read(entryViewModelProvider).selection, isNull);
          expect(scoped.read(entryViewModelProvider).result, isNull);
          expect(scoped.read(entryViewModelProvider).searching, isFalse);
          expect(
            scoped.read(onsiteApplicationViewModelProvider).request,
            isNull,
          );
          expect(
            scoped.read(onsiteApplicationViewModelProvider).review,
            isNull,
          );
          expect(
            repository.onsiteApplications(repository.scope)!.single.status,
            EntryBookingStatus.pending,
          );
          expect(repository.totals(repository.scope)!.entered, 0);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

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
        expect(shown.stats.map((s) => s.value), ['3건', '1건']);
        final value = keyed('home_next_schedule_value');
        await tester.ensureVisible(value);
        final paragraph = tester.renderObject<RenderParagraph>(value);
        expect(paragraph.text.toPlainText(), shown.nextSchedule!.value);
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(paragraph.maxLines, isNull);
        final cardBounds = tester.getRect(find.byType(HomeShowCard));
        final textBounds = tester.getRect(value);
        expect(textBounds.left, greaterThanOrEqualTo(cardBounds.left));
        expect(textBounds.right, lessThanOrEqualTo(cardBounds.right));
        expect(textBounds.bottom, lessThanOrEqualTo(cardBounds.bottom));
        final text = paragraph.text.toPlainText();
        final lastGlyph = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: text.length - 1, extentOffset: text.length),
        );
        expect(lastGlyph, hasLength(1));
        expect(lastGlyph.single.right, lessThanOrEqualTo(paragraph.size.width));
        expect(
          lastGlyph.single.bottom,
          lessThanOrEqualTo(paragraph.size.height),
        );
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
    expect(card(tester).nextSchedule!.value, '일정 없음');
    await keyTap(tester, 'home_case_midnight');
    expect(card(tester).type, HomeShowCardType.dDay);
    expect(tester.takeException(), isNull);
  });

  for (final flavor in Flavor.values) {
    testWidgets('$flavor 일반 홈은 인증을 유지하고 합성 카드는 dev 프리뷰에서만 나타난다', (
      tester,
    ) async {
      final container = await start(
        tester,
        flavor: flavor,
        useConcertMock: false,
        session: const Session(accessToken: 'synthetic-home'),
        location: AppRoutes.home,
      );
      await tap(tester, shellTab(0));
      await tap(tester, shellTab(1));
      await tap(tester, shellTab(1));
      await tap(tester, shellTab(0));
      expect(find.byType(DevHomeDemo), findsNothing);
      expect(find.byType(LiveHomeOperationsSection), findsOneWidget);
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
    expect(card(tester).stats.map((s) => s.value), ['4건', '1건']);
    expect(keyed('home_next_schedule_value'), findsOneWidget);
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

  testWidgets('홈으로 떠난 선택은 같은 프레임의 과거 입장 확정으로 소비되지 않는다', (tester) async {
    await start(tester);
    await tap(tester, homeActions().last);
    await keyTap(tester, 'entry_case_guest_1');
    final scoped = ProviderScope.containerOf(
      tester.element(find.byType(EntryDemoView)),
    );
    final staleConfirm = tester
        .widget<AppButton>(keyed('entry_confirm'))
        .onPressed!;

    await tester.tap(keyed('entry_back'));
    staleConfirm();
    await tester.pumpAndSettle();
    staleConfirm();

    expect(scoped.read(entryViewModelProvider).selection, isNull);
    expect(scoped.read(entryViewModelProvider).result, isNull);
    expect(card(tester).stats.map((s) => s.value), ['0명', '3명']);
    await tap(tester, homeActions().last);
    await keyTap(tester, 'entry_case_guest_1');
    expect(keyed('entry_result'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final application in [true, false]) {
    testWidgets(
      '인증 홈 ${application ? '신청 시트' : '입장 선택'} 위 루트 갤러리는 시스템 뒤로가기로만 닫히고 상태는 유지한다',
      (tester) async {
        final container = await start(
          tester,
          session: const Session(accessToken: 'synthetic-home'),
          location: AppRoutes.home,
        );
        await tap(
          tester,
          application ? homeActions().first : homeActions().last,
        );
        if (!application) await keyTap(tester, 'entry_case_guest_1');
        final scoped = ProviderScope.containerOf(
          tester.element(
            find.byType(application ? OnsiteApplicationView : EntryDemoView),
          ),
        );
        final request = scoped.read(onsiteApplicationViewModelProvider).request;
        final selection = scoped.read(entryViewModelProvider).selection;
        final repository = scoped.read(entryRepositoryProvider);
        container.read(routerProvider).push(AppRoutes.devWidgets);
        await tester.pumpAndSettle();
        expect(find.byType(WidgetGalleryView), findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        expect(find.byType(WidgetGalleryView), findsNothing);
        expect(
          keyed(application ? 'onsite_application_sheet' : 'entry_result'),
          findsOneWidget,
        );
        expect(
          scoped.read(onsiteApplicationViewModelProvider).request,
          same(request),
        );
        expect(scoped.read(entryViewModelProvider).selection, same(selection));
        expect(scoped.read(entryRepositoryProvider), same(repository));
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        if (application) {
          expect(keyed('onsite_application_sheet'), findsNothing);
          expect(keyed('onsite_page'), findsOneWidget);
        } else {
          expect(find.byType(HomeConcertCard), findsOneWidget);
          expect(scoped.read(entryViewModelProvider).selection, isNull);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('다른 탭 전경에서 과거 현장 이동 콜백과 시스템 뒤로가기는 홈 상태를 소비하지 않는다', (
    tester,
  ) async {
    final container = await start(
      tester,
      session: const Session(accessToken: 'synthetic-home'),
      location: AppRoutes.home,
    );
    await tap(tester, homeActions().first);
    await keyTap(tester, 'onsite_close_sheet');
    final previous = tester.widget<OnsiteApplicationView>(
      find.byType(OnsiteApplicationView),
    );
    final router = container.read(routerProvider);
    router.go(AppRoutes.recruit);
    await tester.pumpAndSettle();

    expect(previous.onLookup, returnsNormally);
    expect(
      () => previous.onInspectBooking('demo-booking-pair'),
      returnsNormally,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    router.go(AppRoutes.home);
    await tester.pumpAndSettle();

    expect(keyed('onsite_page'), findsOneWidget);
    expect(find.byType(EntryDemoView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('폐기된 홈 경로의 현장 이동 콜백은 provider를 읽지 않는다', (tester) async {
    final container = await start(tester);
    await tap(tester, homeActions().first);
    await keyTap(tester, 'onsite_close_sheet');
    final previous = tester.widget<OnsiteApplicationView>(
      find.byType(OnsiteApplicationView),
    );
    container.read(routerProvider).go(AppRoutes.devWidgets);
    await tester.pumpAndSettle();

    expect(previous.onLookup, returnsNormally);
    expect(
      () => previous.onInspectBooking('demo-booking-pair'),
      returnsNormally,
    );
    await tester.pumpAndSettle();

    expect(find.byType(WidgetGalleryView), findsOneWidget);
    expect(find.byType(EntryDemoView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('자기 밴드 입금 담당은 입금을 확인할 수 있지만 이름 찾기와 확인 행 입장은 비활성이다', (
    tester,
  ) async {
    await start(tester);
    await keyTap(tester, 'entry_dev_cases_toggle');
    await keyTap(tester, 'home_actor_demo-deposit-only');
    await tap(tester, homeActions().first);
    await keyTap(tester, 'onsite_create_pending');
    expect(tester.widget<AppButton>(keyed('onsite_lookup')).onPressed, isNull);
    await rowAction(tester);
    expect(
      tester.widget<AppButton>(keyed('onsite_confirm_deposit')).onPressed,
      isNotNull,
    );
    await keyTap(tester, 'onsite_confirm_deposit');

    final action = find.descendant(
      of: keyed('onsite_row_demo-onsite-1'),
      matching: find.byType(AppButton),
    );
    expect(tester.widget<AppButton>(action).onPressed, isNull);
    expect(tester.widget<AppButton>(keyed('onsite_lookup')).onPressed, isNull);
    expect(keyed('onsite_outcome_confirmed'), findsOneWidget);
    expect(find.byType(EntryDemoView), findsNothing);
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

  for (final gallery in [true, false]) {
    for (final stage in ['create', 'review', 'list', 'entry', 'scan']) {
      testWidgets(
        '${gallery ? '루트 갤러리' : '다른 탭'} 아래 $stage의 과거 UI 명령은 상태와 원장을 바꾸지 않는다',
        (tester) async {
          final container = await start(
            tester,
            session: const Session(accessToken: 'synthetic-home'),
            location: AppRoutes.home,
          );
          final onsite = ['create', 'review', 'list'].contains(stage);
          await tap(tester, onsite ? homeActions().first : homeActions().last);
          if (stage == 'review' || stage == 'list') {
            await keyTap(tester, 'onsite_create_pending');
            if (stage == 'review') await rowAction(tester);
          } else if (stage == 'entry') {
            await keyTap(tester, 'entry_case_guest_1');
          }
          if (stage != 'create') {
            await keyTap(tester, 'entry_dev_cases_toggle');
          }
          final scoped = ProviderScope.containerOf(
            tester.element(
              find.byType(onsite ? OnsiteApplicationView : EntryDemoView),
            ),
          );
          final repository = scoped.read(entryRepositoryProvider);
          final scope = repository.scope;
          final keys = switch (stage) {
            'create' => ['onsite_create_pending', 'onsite_close_sheet'],
            'review' => [
              'onsite_confirm_deposit',
              'onsite_cancel_review',
              'onsite_cancel_application',
              'onsite_revoke_review',
            ],
            'list' => [
              'onsite_open_sheet',
              'onsite_lookup',
              'onsite_close_sales',
            ],
            'entry' => [
              'entry_confirm',
              'entry_close_result',
              'entry_revoke_before_confirm',
            ],
            _ => [
              'entry_case_guest_1',
              'entry_name_search',
              'entry_case_denied',
            ],
          };
          final commands = <({String key, VoidCallback run})>[
            for (final key in keys)
              (key: key, run: tester.widget<AppButton>(keyed(key)).onPressed!),
            if (stage == 'list')
              (
                key: 'pending_row_review',
                run: tester
                    .widget<AppButton>(
                      find.descendant(
                        of: keyed('onsite_row_demo-onsite-1'),
                        matching: find.byType(AppButton),
                      ),
                    )
                    .onPressed!,
              ),
          ];
          final router = container.read(routerProvider);
          if (gallery) {
            router.push(AppRoutes.devWidgets);
            await tester.pumpAndSettle();
          } else {
            await tap(tester, shellTab(1));
          }
          final beforeEntry = scoped.read(entryViewModelProvider);
          final beforeOnsite = scoped.read(onsiteApplicationViewModelProvider);

          for (final command in commands) {
            expect(command.run, returnsNormally, reason: command.key);
            expect(
              scoped.read(entryViewModelProvider),
              same(beforeEntry),
              reason: command.key,
            );
            expect(
              scoped.read(onsiteApplicationViewModelProvider),
              same(beforeOnsite),
              reason: command.key,
            );
            expect(
              repository.onsiteSalesOpen(scope),
              isTrue,
              reason: command.key,
            );
            expect(repository.totals(scope)!.entered, 0, reason: command.key);
            expect(repository.totals(scope)!.confirmed, 3, reason: command.key);
            expect(
              repository.onsiteApplications(scope),
              hasLength(stage == 'review' || stage == 'list' ? 1 : 0),
              reason: command.key,
            );
          }
          if (gallery) {
            router.pop();
            await tester.pumpAndSettle();
          } else {
            await tap(tester, shellTab(0));
          }
          expect(
            keyed(switch (stage) {
              'create' => 'onsite_application_sheet',
              'review' => 'onsite_transfer_review',
              'list' => 'onsite_page',
              'entry' => 'entry_result',
              _ => 'entry_scan',
            }),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final depositOnly in [false, true]) {
    testWidgets(
      '마감 후 ${depositOnly ? '입금 전용' : '입장 겸임'} 담당자는 같은 대기 신청을 확인하고 신규 접수는 못 한다',
      (tester) async {
        await start(
          tester,
          session: const Session(accessToken: 'synthetic-home'),
          location: AppRoutes.home,
        );
        if (depositOnly) {
          await keyTap(tester, 'entry_dev_cases_toggle');
          await keyTap(tester, 'home_actor_demo-deposit-only');
        }
        await tap(tester, homeActions().first);
        await keyTap(tester, 'onsite_create_pending');
        final scoped = ProviderScope.containerOf(
          tester.element(find.byType(OnsiteApplicationView)),
        );
        final repository = scoped.read(entryRepositoryProvider);
        final scope = repository.scope;
        await keyTap(tester, 'entry_dev_cases_toggle');
        await keyTap(tester, 'onsite_close_sales');
        await keyTap(tester, 'onsite_back');
        expect(card(tester).key, const ValueKey('home_card_dayClosed'));
        expect(card(tester).onSecondaryPressed, isNull);
        expect(card(tester).onPrimaryPressed, isNotNull);

        await tap(tester, homeActions().last);
        if (!depositOnly) await keyTap(tester, 'entry_onsite_application');

        final returned = ProviderScope.containerOf(
          tester.element(find.byType(OnsiteApplicationView)),
        );
        expect(returned.read(entryRepositoryProvider), same(repository));
        expect(repository.scope, same(scope));
        expect(keyed('onsite_application_sheet'), findsNothing);
        expect(
          tester.widget<AppButton>(keyed('onsite_open_sheet')).onPressed,
          isNull,
        );
        expect(repository.openOnsiteApplication(scope), isNull);
        expect(
          repository.onsiteApplications(scope)!.single.status,
          EntryBookingStatus.pending,
        );
        await rowAction(tester);
        await keyTap(tester, 'onsite_confirm_deposit');
        expect(
          repository.onsiteApplications(scope)!.single.status,
          EntryBookingStatus.confirmed,
        );
        expect(repository.onsiteSalesOpen(scope), isFalse);
        expect(repository.openOnsiteApplication(scope), isNull);
        if (depositOnly) {
          expect(
            tester.widget<AppButton>(keyed('onsite_lookup')).onPressed,
            isNull,
          );
        } else {
          expect(repository.totals(scope)!.confirmed, 5);
          expect(repository.totals(scope)!.entered, 0);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final stage in ['draft', 'review', 'selection']) {
    testWidgets('인증 홈 탭 재선택은 $stage만 폐기하고 같은 원장으로 카드에 돌아온다', (tester) async {
      await start(
        tester,
        session: const Session(accessToken: 'synthetic-home'),
        location: AppRoutes.home,
      );
      await tap(
        tester,
        stage == 'selection' ? homeActions().last : homeActions().first,
      );
      if (stage == 'review') {
        await keyTap(tester, 'onsite_create_pending');
        await rowAction(tester);
      } else if (stage == 'selection') {
        await keyTap(tester, 'entry_case_guest_1');
      }
      final scoped = ProviderScope.containerOf(
        tester.element(
          find.byType(
            stage == 'selection' ? EntryDemoView : OnsiteApplicationView,
          ),
        ),
      );
      final repository = scoped.read(entryRepositoryProvider);
      final scope = repository.scope;
      final before = scoped.read(onsiteApplicationViewModelProvider);
      final stale = tester
          .widget<AppButton>(
            keyed(switch (stage) {
              'draft' => 'onsite_create_pending',
              'review' => 'onsite_confirm_deposit',
              _ => 'entry_confirm',
            }),
          )
          .onPressed!;

      await tester.tap(shellTab(0));
      stale();
      await tester.pumpAndSettle();
      stale();

      expect(find.byType(HomeConcertCard), findsOneWidget);
      final returned = ProviderScope.containerOf(
        tester.element(find.byType(HomeConcertCard)),
      );
      expect(returned.read(entryRepositoryProvider), same(repository));
      expect(repository.scope, same(scope));
      final after = returned.read(onsiteApplicationViewModelProvider);
      expect(after.request, isNull);
      expect(after.review, isNull);
      expect(after.outcome, isNull);
      expect(returned.read(entryViewModelProvider).selection, isNull);
      expect(returned.read(entryViewModelProvider).result, isNull);
      expect(
        repository.onsiteApplications(scope),
        hasLength(stage == 'review' ? 1 : 0),
      );
      if (before.request case final request?) {
        expect(
          repository.createOnsiteApplication(request),
          OnsiteVerdict.denied,
        );
      }
      if (before.review case final review?) {
        expect(repository.confirmOnsiteDeposit(review), OnsiteVerdict.denied);
      }
      expect(card(tester).stats.map((s) => s.value), ['0명', '3명']);
      expect(tester.takeException(), isNull);
    });
  }
}
