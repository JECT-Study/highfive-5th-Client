import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/core/storage/secure_store.dart';
import 'package:dio/dio.dart';
import 'package:highfive/features/auth/data/dto/login_response_dto.dart';
import 'package:highfive/features/auth/data/repositories/auth_repository.dart';
import 'package:highfive/features/auth/data/repositories/session_repository.dart';
import 'package:highfive/features/auth/data/services/apple_auth_service.dart';
import 'package:highfive/features/auth/data/services/auth_service.dart';
import 'package:highfive/features/auth/data/services/google_auth_service.dart';
import 'package:highfive/features/auth/data/services/kakao_auth_service.dart';
import 'package:highfive/features/auth/models/next_step.dart';
import 'package:highfive/features/auth/models/social_provider.dart';
import 'package:highfive/features/auth/models/term.dart';
import 'package:highfive/features/auth/presentation/providers/auth_providers.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/views/account_restricted_view.dart';
import 'package:highfive/features/auth/presentation/view_models/terms_view_model.dart';
import 'package:highfive/features/auth/presentation/views/login_view.dart';
import 'package:highfive/features/auth/presentation/views/terms_agreement_sheet.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:social_signin_kit/social_signin_kit.dart';

/// 응답 시점을 테스트가 정하고 받은 제공자 값을 기록한다.
class _FakeAuthService extends AuthService {
  _FakeAuthService() : super(Dio());

  final response = Completer<LoginResponseDto>();
  final providers = <String>[];

  @override
  Future<LoginResponseDto> login(
    String provider, {
    required String providerToken,
    String? authorizationCode,
  }) {
    providers.add(provider);
    return response.future;
  }
}

/// 카카오 SDK 대신 [token]을 돌려준다. null이면 사용자가 취소한 것과 같다.
class _FakeKakaoAuthService extends KakaoAuthService {
  _FakeKakaoAuthService([this.token = 'kakao-token']);

  final String? token;

  @override
  Future<String?> login() async => token;
}

/// Google SDK 대신 [token]을 돌려준다. null이면 사용자가 취소한 것과 같다.
class _FakeGoogleAuthService extends GoogleAuthService {
  _FakeGoogleAuthService([this.token = 'google-token'])
    : super(iosClientId: '', serverClientId: '');

  final String? token;

  @override
  Future<String?> login() async => token;
}

/// Apple SDK 대신 고정 토큰을 돌려준다.
class _FakeAppleAuthService extends AppleAuthService {
  @override
  Future<({String identityToken, String authorizationCode})?> login() async =>
      (identityToken: 'apple-token', authorizationCode: 'apple-code');
}

Future<void> _pump(
  WidgetTester tester,
  AuthService service, {
  KakaoAuthService? kakao,
  ThemeData? theme,
  SessionExpiry? expiry,
  List<Term>? terms,
}) async {
  FlutterSecureStorage.setMockInitialValues({
    if (terms != null) ...{
      SecureStore.accessTokenKey: 'test',
      SecureStore.nextStepKey: NextStep.terms.name,
    },
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (terms != null)
          termsViewModelProvider.overrideWithBuild(
            (_, _) async => TermsState(terms: terms),
          ),
        authRepositoryProvider.overrideWithValue(
          AuthRepository(
            service,
            kakao ?? _FakeKakaoAuthService(),
            _FakeGoogleAuthService(),
            _FakeAppleAuthService(),
          ),
        ),
        sessionExpiryProvider.overrideWithValue(expiry ?? SessionExpiry()),
        sessionRepositoryProvider.overrideWithValue(
          SessionRepository(SecureStore(const FlutterSecureStorage())),
        ),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        home: LoginView(onViewTerm: (_) {}),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _buttonFinder(SocialProvider provider) =>
    find.byKey(LoginView.buttonKey(provider));

Finder _loader(SocialProvider provider) => find.descendant(
  of: _buttonFinder(provider),
  matching: find.byKey(const ValueKey('appButton_loader')),
);

const _response = LoginResponseDto(
  accessToken: 'a',
  refreshToken: 'r',
  user: LoginUserDto(id: 1, status: 'ACTIVE'),
  nextStep: 'HOME',
);

void main() {
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  testWidgets('긴 약관 목록을 내려도 계속하기가 시스템 영역 위에서 눌린다', (tester) async {
    const size = Size(466, 480);
    const safe = FakeViewPadding(right: 84, bottom: 34);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size
      ..padding = safe
      ..viewPadding = safe;
    addTearDown(tester.view.reset);
    await _pump(
      tester,
      _FakeAuthService(),
      terms: [
        for (var id = 1; id <= 7; id++)
          Term(
            id: id,
            title: '약관 $id',
            required: true,
            contentUrl: 'https://example.test/terms/$id',
          ),
      ],
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(TermsAgreementSheet.allKey));
    await tester.pumpAndSettle();
    final submit = find.byKey(TermsAgreementSheet.submitKey);
    expect(submit.hitTestable(), findsNothing);
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    expect(tester.widget<AppButton>(submit).onPressed, isNotNull);
    expect(submit.hitTestable(), findsOneWidget);
    final rect = tester.getRect(submit);
    expect(rect.right, lessThanOrEqualTo(size.width - safe.right));
    expect(rect.bottom, lessThanOrEqualTo(size.height - safe.bottom));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(submit, findsOneWidget);
  }, variant: ios);

  for (final theme in [AppTheme.light, AppTheme.concertDark]) {
    testWidgets('${theme.brightness.name} 테마에서 버튼은 제공자 색, 안내 글자는 앱 테마 색을 쓴다', (
      tester,
    ) async {
      await _pump(tester, _FakeAuthService(), theme: theme);

      final colors = theme.extension<AppColors>()!;
      for (final provider in SocialProvider.values) {
        final button = _buttonFinder(provider);
        final material = tester.widget<Material>(
          find.descendant(of: button, matching: find.byType(Material)),
        );
        final palette = socialLoginProviderData(
          Social.values.byName(provider.name),
        ).appearanceStyle(SocialButtonAppearance.providerDefault);
        expect(material.color, palette.backgroundColor, reason: provider.name);
      }
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text && widget.style?.color == colors.mutedCaption,
        ),
        findsNWidgets(2),
      );
    }, variant: ios);
  }

  testWidgets('iOS는 카카오·Apple·Google 버튼을 순서대로 보여준다', (tester) async {
    await _pump(tester, _FakeAuthService());

    final tops = [
      for (final provider in SocialProvider.values)
        tester.getTopLeft(_buttonFinder(provider)).dy,
    ];
    expect(tops, orderedEquals([...tops]..sort()));
    for (final provider in SocialProvider.values) {
      expect(_loader(provider), findsNothing);
    }
  }, variant: ios);

  testWidgets('Android는 카카오와 Google 버튼만 한 칸 간격으로 보여준다', (tester) async {
    await _pump(tester, _FakeAuthService());

    expect(_buttonFinder(SocialProvider.apple), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Apple')), findsNothing);
    final kakao = _buttonFinder(SocialProvider.kakao);
    final google = _buttonFinder(SocialProvider.google);
    expect(find.byType(SocialButton), findsNWidgets(2));
    expect(kakao.hitTestable(), findsOneWidget);
    expect(google.hitTestable(), findsOneWidget);
    expect(
      tester.getTopLeft(google).dy - tester.getBottomLeft(kakao).dy,
      AppSpacing.x2_5,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('충분히 긴 화면에서는 로고가 시안처럼 위에서 119에 있다', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pump(tester, _FakeAuthService());

    expect(tester.getTopLeft(find.byKey(LoginView.introKey)).dy, 119);
  });

  testWidgets('짧은 화면에서는 로고 위 여백이 줄고 소개 ↔ 버튼 사이는 32 이상이다', (tester) async {
    tester.view.physicalSize = const Size(375, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pump(tester, _FakeAuthService());

    final introTop = tester.getTopLeft(find.byKey(LoginView.introKey)).dy;
    final gap =
        tester.getTopLeft(_buttonFinder(SocialProvider.kakao)).dy -
        tester.getBottomLeft(find.byKey(LoginView.introKey)).dy;
    expect(introTop, lessThan(119));
    expect(gap, greaterThanOrEqualTo(32));
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('320 화면에서 글자 배율 $scale배로 마지막 로그인 버튼까지 접근할 수 있다', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pump(tester, _FakeAuthService());
      final lastButton = _buttonFinder(SocialProvider.values.last);
      await tester.ensureVisible(lastButton);
      await tester.pumpAndSettle();

      expect(lastButton.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final provider in SocialProvider.values) {
    testWidgets('$provider 버튼을 누르면 그 제공자로 한 번만 요청하고 그 버튼만 로딩이다', (
      tester,
    ) async {
      final service = _FakeAuthService();
      await _pump(tester, service);

      final button = _buttonFinder(provider);
      final size = tester.getSize(button);
      final label = tester
          .widget<Text>(
            find.descendant(of: button, matching: find.byType(Text)),
          )
          .data!;
      final accessibleButton = find.bySemanticsLabel(label);
      expect(
        tester.getSemantics(accessibleButton),
        isSemantics(isButton: true, hasTapAction: true),
      );

      await tester.tap(_buttonFinder(provider));
      await tester.pump();
      for (final other in SocialProvider.values) {
        await tester.tap(_buttonFinder(other));
      }
      await tester.pump();

      expect(service.providers, [provider.name]);
      for (final other in SocialProvider.values) {
        expect(
          _loader(other),
          other == provider ? findsOneWidget : findsNothing,
        );
      }
      expect(tester.getSize(button), size);
      expect(
        tester.getSemantics(accessibleButton),
        isSemantics(
          value: '로딩 중',
          isButton: true,
          isEnabled: false,
          hasTapAction: false,
          isLiveRegion: true,
        ),
      );

      service.response.complete(_response);
      await tester.pumpAndSettle();
      expect(_loader(provider), findsNothing);
      expect(
        tester.getSemantics(accessibleButton),
        isSemantics(hasTapAction: true),
      );
    }, variant: ios);
  }

  testWidgets('카카오 로그인을 취소하면 오류 안내 없이 버튼 로딩이 풀린다', (tester) async {
    await _pump(tester, _FakeAuthService(), kakao: _FakeKakaoAuthService(null));

    await tester.tap(_buttonFinder(SocialProvider.kakao));
    await tester.pumpAndSettle();

    expect(find.byType(AppDialog), findsNothing);
    expect(_loader(SocialProvider.kakao), findsNothing);
  });

  testWidgets('로그인에 실패하면 오류 안내를 띄우고 버튼 로딩이 풀린다', (tester) async {
    final service = _FakeAuthService();
    await _pump(tester, service);

    await tester.tap(_buttonFinder(SocialProvider.kakao));
    await tester.pump();
    service.response.completeError(Exception('network'));
    await tester.pumpAndSettle();

    expect(find.byType(AppDialog), findsOneWidget);
    expect(_loader(SocialProvider.kakao), findsNothing);
  });

  testWidgets('이용 제한 계정으로 로그인하면 제한 안내를 보이고, 닫으면 로그인 화면으로 돌아온다', (tester) async {
    final service = _FakeAuthService();
    await _pump(tester, service);

    await tester.tap(_buttonFinder(SocialProvider.kakao));
    await tester.pump();
    service.response.completeError(
      const ApiException(
        statusCode: 403,
        code: 'AUTH_010',
        data: {'reason': '욕설', 'restrictedUntil': '2099-12-10T23:59:59'},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppDialog), findsNothing);
    expect(find.byType(AccountRestrictedView), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(AccountRestrictedView.reasonKey)).data,
      '욕설',
    );
    expect(
      tester.widget<Text>(find.byKey(AccountRestrictedView.periodKey)).data,
      AccountRestrictedView.periodLabel(DateTime(2099, 12, 10, 23, 59, 59)),
    );

    await tester.tap(find.byKey(AccountRestrictedView.closeKey));
    await tester.pumpAndSettle();

    expect(find.byType(AccountRestrictedView), findsNothing);
    expect(_buttonFinder(SocialProvider.kakao), findsOneWidget);
  });

  testWidgets('다른 기기 로그인으로 세션이 끝나면 로그인 화면에 안내 팝업을 한 번 띄운다', (tester) async {
    final expiry = SessionExpiry();
    await _pump(tester, _FakeAuthService(), expiry: expiry);

    expiry.notify('AUTH_008');
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(AppDialog),
        matching: find.byType(AppButton),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppDialog), findsNothing);
  });
}
