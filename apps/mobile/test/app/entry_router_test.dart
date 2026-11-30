import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/auth/models/next_step.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/dev_gallery/presentation/views/widget_gallery_view.dart';
import 'package:highfive/features/entry/presentation/providers/entry_providers.dart';
import 'package:highfive/features/entry/presentation/view_models/entry_view_model.dart';
import 'package:highfive/features/entry/presentation/view_models/onsite_application_view_model.dart';
import 'package:highfive/features/entry/presentation/views/entry_demo_view.dart';
import 'package:highfive/features/entry/presentation/views/onsite_application_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';

class _PreviewSession extends SessionViewModel {
  _PreviewSession(this.session);

  final Session? session;

  @override
  Future<Session?> build() async => session;
}

Future<ProviderContainer> _container(Flavor flavor, Session? session) async {
  final container = ProviderContainer(
    overrides: [
      appEnvProvider.overrideWithValue(AppEnv.forFlavorName(flavor.name)),
      sessionExpiryProvider.overrideWithValue(SessionExpiry()),
      sessionProvider.overrideWith(() => _PreviewSession(session)),
    ],
  );
  await container.read(sessionProvider.future);
  return container;
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

List<int> _visibleTotals(WidgetTester tester) {
  final text = tester
      .widget<Text>(find.byKey(const ValueKey('entry_totals')))
      .data!;
  return RegExp(r'\d+')
      .allMatches(text)
      .map((match) => int.parse(match[0]!))
      .toList();
}

void main() {
  for (final direct in [false, true]) {
    for (final stage in ['application', 'review', 'selection']) {
      testWidgets(
        '${direct ? '직접' : '갤러리'} 진입 $stage 위 오버레이는 뒤로가기 한 번으로 닫히고 같은 원장의 단계를 보존한다',
        (tester) async {
          final container = await _container(Flavor.dev, null);
          addTearDown(container.dispose);
          final router = container.read(routerProvider);
          router.go(direct ? AppRoutes.devEntry : AppRoutes.devWidgets);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp.router(
                theme: AppTheme.light,
                routerConfig: router,
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (!direct) await _tap(tester, 'entry_demo_link');
          await _tap(tester, 'entry_onsite_application');
          await _tap(tester, 'onsite_open_sheet');
          if (stage != 'application') {
            await _tap(tester, 'onsite_create_pending');
            final action = find.descendant(
              of: find.byKey(const ValueKey('onsite_row_demo-onsite-1')),
              matching: find.byType(AppButton),
            );
            await tester.ensureVisible(action);
            await tester.tap(action);
            await tester.pumpAndSettle();
            if (stage == 'selection') {
              await _tap(tester, 'onsite_confirm_deposit');
              await tester.ensureVisible(action);
              await tester.tap(action);
              await tester.pumpAndSettle();
            }
          }
          final surface = stage == 'selection'
              ? find.byType(EntryDemoView)
              : find.byType(OnsiteApplicationView);
          final scoped = ProviderScope.containerOf(tester.element(surface));
          final repository = scoped.read(entryRepositoryProvider);
          final scope = repository.scope;
          final onsite = scoped.read(onsiteApplicationViewModelProvider);
          final selection = scoped.read(entryViewModelProvider).selection;
          final stageKey = switch (stage) {
            'application' => 'onsite_application_sheet',
            'review' => 'onsite_transfer_review',
            _ => 'entry_result',
          };
          expect(find.byKey(ValueKey(stageKey)), findsOneWidget);
          router.push(AppRoutes.devWidgets);
          await tester.pumpAndSettle();
          expect(find.byType(WidgetGalleryView), findsOneWidget);
          expect(find.byKey(ValueKey(stageKey)), findsNothing);

          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();

          expect(find.byType(WidgetGalleryView), findsNothing);
          expect(find.byKey(ValueKey(stageKey)), findsOneWidget);
          expect(
            ProviderScope.containerOf(tester.element(surface)),
            same(scoped),
          );
          expect(scoped.read(entryRepositoryProvider), same(repository));
          expect(repository.scope, same(scope));
          expect(
            scoped.read(onsiteApplicationViewModelProvider).request,
            same(onsite.request),
          );
          expect(
            scoped.read(onsiteApplicationViewModelProvider).review,
            same(onsite.review),
          );
          expect(
            scoped.read(entryViewModelProvider).selection,
            same(selection),
          );
          expect(_visibleTotals(tester), [0, stage == 'selection' ? 5 : 3]);
          expect(
            GoRouterState.of(tester.element(surface)).matchedLocation,
            AppRoutes.devEntry,
          );
          if (stage == 'selection') {
            expect(selection!.bookingId, 'demo-onsite-1');
            await _tap(tester, 'entry_close_result');
            expect(find.byKey(const ValueKey('entry_search')), findsOneWidget);
          } else {
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
            expect(find.byKey(ValueKey(stageKey)), findsNothing);
            expect(find.byKey(const ValueKey('onsite_page')), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final session in const <Session?>[
    null,
    Session(accessToken: 'synthetic', nextStep: NextStep.terms),
  ]) {
    testWidgets('dev 직접 진입은 합성 세션 ${session?.nextStep}에서도 열리고 일반 경로는 보호된다', (
      tester,
    ) async {
      final container = await _container(Flavor.dev, session);
      addTearDown(container.dispose);
      final router = container.read(routerProvider);
      router.go(AppRoutes.devEntry);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(EntryDemoView), findsOneWidget);
      expect(
        sessionRedirect(
          AsyncData<Session?>(session),
          AppRoutes.showEntryOf('demo-concert'),
          allowDevEntry: true,
        ),
        AppRoutes.login,
      );
    });
  }

  for (final systemBack in [false, true]) {
    testWidgets(
      '직접 진입의 ${systemBack ? '시스템' : '화면'} 뒤로가기는 빈 화면 대신 갤러리 경로로 이동한다',
      (tester) async {
        final container = await _container(Flavor.dev, null);
        addTearDown(container.dispose);
        final router = container.read(routerProvider);
        router.go(AppRoutes.devEntry);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: AppTheme.light,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(router.canPop(), isFalse);
        // 시스템이 제스처 시작 전에 읽는 경로의 pop 정책도 확인한다.
        expect(
          ModalRoute.of(tester.element(find.byType(EntryDemoView)))!
              .popDisposition,
          RoutePopDisposition.doNotPop,
        );

        if (systemBack) {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        } else {
          await _tap(tester, 'entry_back');
        }

        expect(find.byType(EntryDemoView), findsNothing);
        final gallery = find.byType(WidgetGalleryView);
        expect(gallery, findsOneWidget);
        expect(
          GoRouterState.of(tester.element(gallery)).matchedLocation,
          AppRoutes.devWidgets,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('dev 갤러리의 명시적 링크로 합성 입장 흐름에 진입한다', (tester) async {
    final container = await _container(Flavor.dev, null);
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    router.go(AppRoutes.devWidgets);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('entry_demo_link')));
    await tester.pumpAndSettle();

    expect(find.byType(EntryDemoView), findsOneWidget);
    final entryContext = tester.element(find.byType(EntryDemoView));
    expect(GoRouterState.of(entryContext).matchedLocation, AppRoutes.devEntry);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('entry_demo_link')), findsOneWidget);
    expect(find.byType(EntryDemoView), findsNothing);
    expect(
      GoRouterState.of(tester.element(find.byType(WidgetGalleryView)))
          .matchedLocation,
      AppRoutes.devWidgets,
    );
  });

  for (final direct in [false, true]) {
    for (final systemBack in [false, true]) {
      testWidgets(
        '${direct ? '직접' : '갤러리'} 진입 검색의 ${systemBack ? '시스템' : '상단'} 뒤로가기는 같은 원장의 스캔으로 복귀하고 종료 후 상태를 버린다',
        (tester) async {
          final container = await _container(Flavor.dev, null);
          addTearDown(container.dispose);
          final router = container.read(routerProvider);
          router.go(direct ? AppRoutes.devEntry : AppRoutes.devWidgets);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp.router(
                theme: AppTheme.light,
                routerConfig: router,
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (!direct) await _tap(tester, 'entry_demo_link');
          await _tap(tester, 'entry_name_search');
          await tester.enterText(
            find.byKey(const ValueKey('entry_search_query')),
            '가상',
          );
          await tester.pumpAndSettle();
          final detail = find.descendant(
            of: find.byKey(
              const ValueKey('entry_search_booking_demo-booking-pair'),
            ),
            matching: find.byType(AppIconButton),
          );
          await tester.ensureVisible(detail);
          await tester.tap(detail);
          await tester.pumpAndSettle();
          await _tap(tester, 'entry_confirm');
          expect(_visibleTotals(tester), [1, 3]);
          await _tap(tester, 'entry_next_scan');
          expect(find.byKey(const ValueKey('entry_search')), findsOneWidget);
          expect(
            ModalRoute.of(tester.element(find.byType(EntryDemoView)))!
                .popDisposition,
            RoutePopDisposition.doNotPop,
          );

          if (systemBack) {
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
          } else {
            await _tap(tester, 'entry_search_back');
          }

          expect(find.byKey(const ValueKey('entry_scan')), findsOneWidget);
          expect(_visibleTotals(tester), [1, 3]);
          await _tap(tester, 'entry_name_search');
          expect(
            find.byKey(const ValueKey('entry_search_initial')),
            findsOneWidget,
          );
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller!.text,
            isEmpty,
          );
          await _tap(tester, 'entry_search_back');
          await _tap(tester, 'entry_case_guest_1');
          expect(find.byKey(const ValueKey('entry_duplicate')), findsOneWidget);
          await _tap(tester, 'entry_back');
          expect(find.byType(WidgetGalleryView), findsOneWidget);
          await _tap(tester, 'entry_demo_link');
          expect(_visibleTotals(tester), [0, 3]);
          await _tap(tester, 'entry_name_search');
          expect(
            find.byKey(const ValueKey('entry_search_initial')),
            findsOneWidget,
          );
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller!.text,
            isEmpty,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final direct in [false, true]) {
    testWidgets(
      '${direct ? '직접' : '갤러리'} 진입 검색 위 DEV 갤러리는 시스템 뒤로가기 한 번으로 닫히고 검색을 보존한다',
      (tester) async {
        final container = await _container(Flavor.dev, null);
        addTearDown(container.dispose);
        final router = container.read(routerProvider);
        router.go(direct ? AppRoutes.devEntry : AppRoutes.devWidgets);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: AppTheme.light,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (!direct) await _tap(tester, 'entry_demo_link');
        await _tap(tester, 'entry_name_search');
        await tester.enterText(
          find.byKey(const ValueKey('entry_search_query')),
          '가상',
        );
        await tester.pumpAndSettle();
        // DEV 띠처럼 검색을 남겨 둔 채 갤러리를 위에 쌓는다.
        router.push(AppRoutes.devWidgets);
        await tester.pumpAndSettle();
        expect(find.byType(WidgetGalleryView), findsOneWidget);
        expect(find.byKey(const ValueKey('entry_search')), findsNothing);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        expect(find.byType(WidgetGalleryView), findsNothing);
        expect(find.byKey(const ValueKey('entry_search')), findsOneWidget);
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          '가상',
        );
        expect(
          find.byKey(const ValueKey('entry_search_booking_demo-booking-pair')),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey('entry_search_booking_demo-booking-confirmed'),
          ),
          findsOneWidget,
        );
        expect(_visibleTotals(tester), [0, 3]);
        expect(
          GoRouterState.of(tester.element(find.byType(EntryDemoView)))
              .matchedLocation,
          AppRoutes.devEntry,
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('entry_scan')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final denied in [false, true]) {
    testWidgets(
      '동시에 연 입장 프리뷰는 ${denied ? '권한 상실' : '1/3 입장'} 상태를 섞지 않고 복귀 시 보존한다',
      (tester) async {
        final container = await _container(Flavor.dev, null);
        addTearDown(container.dispose);
        final router = container.read(routerProvider);
        router.go(AppRoutes.devEntry);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: AppTheme.light,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _tap(tester, 'entry_case_guest_1');
        if (denied) {
          await _tap(tester, 'entry_dev_cases_toggle');
          await _tap(tester, 'entry_revoke_before_confirm');
          expect(find.byKey(const ValueKey('entry_denied')), findsOneWidget);
        } else {
          await _tap(tester, 'entry_confirm');
          expect(_visibleTotals(tester), [1, 3]);
        }
        // DEV 띠의 동작처럼 첫 프리뷰를 남긴 채 갤러리를 push한다.
        router.push(AppRoutes.devWidgets);
        await tester.pumpAndSettle();
        await _tap(tester, 'entry_demo_link');

        expect(find.byKey(const ValueKey('entry_scan')), findsOneWidget);
        expect(_visibleTotals(tester), [0, 3]);
        await _tap(tester, 'entry_case_guest_1');
        await _tap(tester, 'entry_confirm');
        expect(find.byKey(const ValueKey('entry_complete')), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(WidgetGalleryView), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        if (denied) {
          expect(find.byKey(const ValueKey('entry_denied')), findsOneWidget);
          expect(
            find.byKey(const ValueKey('entry_guest_details')),
            findsNothing,
          );
        } else {
          expect(find.byKey(const ValueKey('entry_complete')), findsOneWidget);
          expect(_visibleTotals(tester), [1, 3]);
        }
        expect(
          GoRouterState.of(tester.element(find.byType(EntryDemoView)))
              .matchedLocation,
          AppRoutes.devEntry,
        );
      },
    );
  }

  test('prod에는 로그인 상태와 관계없이 합성 라우트와 링크가 등록되지 않는다', () async {
    final container = await _container(
      Flavor.prod,
      const Session(accessToken: 'synthetic'),
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    final paths = router.configuration.routes.whereType<GoRoute>().map(
      (route) => route.path,
    );

    expect(paths, isNot(contains(AppRoutes.devEntry)));
    expect(paths, isNot(contains(AppRoutes.devWidgets)));
    expect(
      sessionRedirect(const AsyncData<Session?>(null), AppRoutes.devEntry),
      AppRoutes.login,
    );
  });
}
