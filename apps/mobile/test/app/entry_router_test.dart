import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/auth/models/next_step.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/entry/presentation/views/entry_demo_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';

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
      sessionProvider.overrideWith(() => _PreviewSession(session)),
    ],
  );
  await container.read(sessionProvider.future);
  return container;
}

void main() {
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
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('entry_demo_link')), findsOneWidget);
    expect(find.byType(EntryDemoView), findsNothing);
  });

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
