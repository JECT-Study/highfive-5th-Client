import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/app/app.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/core/storage/secure_store.dart';
import 'package:highfive/features/auth/data/repositories/session_repository.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/views/login_view.dart';
import 'package:highfive/shared/theme/app_colors.dart';

/// 저장된 세션이 없는 상태로 앱을 띄운다.
Widget _app(Flavor flavor) {
  FlutterSecureStorage.setMockInitialValues({});
  return ProviderScope(
    overrides: [
      appEnvProvider.overrideWithValue(
        AppEnv(
          flavor: flavor,
          apiBaseUrl: 'http://localhost',
          kakaoNativeAppKey: 'test',
          googleIosClientId: 'test',
          googleServerClientId: 'test',
        ),
      ),
      sessionExpiryProvider.overrideWithValue(SessionExpiry()),
      sessionRepositoryProvider.overrideWithValue(
        SessionRepository(SecureStore(const FlutterSecureStorage())),
      ),
    ],
    child: const HighfiveApp(),
  );
}

final _devBanner = find.byWidgetPredicate(
  (w) => w is Banner && w.message == 'DEV',
);

void main() {
  testWidgets('첫 화면은 로그인이다', (tester) async {
    await tester.pumpWidget(_app(Flavor.dev));
    await tester.pumpAndSettle();

    expect(find.byType(LoginView), findsOneWidget);
  });

  testWidgets('앱 진입점은 공통 색상 원본에서 선택한 팔레트로 로그인 화면을 연다', (tester) async {
    await tester.pumpWidget(_app(Flavor.prod));
    await tester.pumpAndSettle();

    final theme = Theme.of(tester.element(find.byType(LoginView)));
    expect(theme.brightness, appDefaultBrightness);
    final palette = appDefaultBrightness == Brightness.dark
        ? AppColors.concertDark
        : AppColors.light;
    expect(theme.extension<AppColors>(), same(palette));
    final system = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find
          .ancestor(
            of: find.byType(LoginView),
            matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          )
          .first,
    );
    expect(
      system.value.statusBarIconBrightness,
      theme.brightness == Brightness.dark ? Brightness.light : Brightness.dark,
    );
  });

  testWidgets('dev 환경에서만 DEV 배너를 보여준다', (tester) async {
    await tester.pumpWidget(_app(Flavor.dev));
    await tester.pumpAndSettle();
    expect(_devBanner, findsOneWidget);

    await tester.pumpWidget(_app(Flavor.prod));
    await tester.pumpAndSettle();
    expect(_devBanner, findsNothing);
  });

  testWidgets('기기 글자 크기를 2배로 해도 앱 글자는 커지지 않는다', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    for (final flavor in Flavor.values) {
      await tester.pumpWidget(_app(flavor));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(LoginView));
      expect(
        MediaQuery.textScalerOf(context),
        TextScaler.noScaling,
        reason: '$flavor',
      );
    }
  });
}
