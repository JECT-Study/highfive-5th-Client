import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/app.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/core/push/push_service.dart';
import 'package:highfive/core/storage/secure_store.dart';
import 'package:highfive/features/auth/data/repositories/session_repository.dart';
import 'package:highfive/features/auth/data/repositories/terms_repository.dart';
import 'package:highfive/features/auth/data/services/terms_service.dart';
import 'package:highfive/features/auth/models/next_step.dart';
import 'package:highfive/features/auth/models/profile_options.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/models/term.dart';
import 'package:highfive/features/auth/presentation/providers/profile_providers.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/providers/terms_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/auth/presentation/views/terms_agreement_sheet.dart';
import 'package:highfive/features/notifications/data/repositories/notification_preferences_repository.dart';
import 'package:highfive/features/notifications/data/repositories/notification_repository.dart';
import 'package:highfive/features/notifications/data/repositories/push_token_repository.dart';
import 'package:highfive/features/notifications/models/notification_preferences.dart';
import 'package:highfive/features/notifications/presentation/providers/notification_providers.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';

import '../features/recruitments/fake_recruit_post_list_repository.dart';

class _Preferences implements NotificationPreferencesRepository {
  _Preferences({this.asked = false});

  bool asked;
  NotificationPreferences stored = const NotificationPreferences();

  @override
  Future<NotificationPreferences> load() async => stored;

  @override
  Future<void> save(NotificationPreferences preferences) async =>
      stored = preferences;

  @override
  Future<bool> wasPermissionAsked() async => asked;

  @override
  Future<void> markPermissionAsked() async => asked = true;
}

/// OS가 아직 묻지 않은 기기.
class _Push extends UnavailablePushService {
  @override
  Future<bool> canRequestPermission() async => true;

  @override
  Future<bool> requestPermission() async => true;
}

class _NoTokens implements PushTokenRepository {
  @override
  Future<void> register(String token) async {}

  @override
  Future<void> unregister() async {}
}

/// 약관 시트가 서버에 묻지 않게 빈 목록을 돌려준다.
class _EmptyTermsRepository extends TermsRepository {
  _EmptyTermsRepository() : super(TermsService(Dio()));

  @override
  Future<List<Term>> fetchTerms() async => const [];
}

/// 로그인 안 된 상태로 푸시를 연결한 앱을 띄운다.
Future<ProviderContainer> _open(
  WidgetTester tester, {
  required _Preferences preferences,
}) async {
  FlutterSecureStorage.setMockInitialValues({});
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        pushAvailableProvider.overrideWithValue(true),
        pushServiceProvider.overrideWithValue(_Push()),
        pushTokenRepositoryProvider.overrideWithValue(_NoTokens()),
        notificationPreferencesRepositoryProvider.overrideWithValue(
          preferences,
        ),
        sessionNotificationRepositoryProvider.overrideWithValue(
          SessionNotificationRepository(),
        ),
        termsRepositoryProvider.overrideWithValue(_EmptyTermsRepository()),
        // 온보딩 화면은 서버 선택지를 읽는다. 실패 화면만 보이면 된다.
        profileOptionsProvider.overrideWith(
          (ref) => Future<ProfileOptions>.error(StateError('offline')),
        ),
        sessionConcertRepositoryProvider.overrideWith(
          (ref) => FakeConcertManagementRepository(
            FakeConcertRepository(),
            FakeConcertParticipantsRepository(),
          ),
        ),
        appEnvProvider.overrideWithValue(
          const AppEnv(
            flavor: Flavor.prod,
            apiBaseUrl: 'http://localhost',
            kakaoNativeAppKey: 'test',
            googleIosClientId: 'test',
            googleServerClientId: 'test',
          ),
        ),
        sessionExpiryProvider.overrideWithValue(SessionExpiry()),
        recruitPostListRepositoryProvider.overrideWithValue(
          FakeRecruitPostListRepository(),
        ),
        sessionRepositoryProvider.overrideWithValue(
          SessionRepository(SecureStore(const FlutterSecureStorage())),
        ),
      ],
      child: const HighfiveApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(HighfiveApp)));
}

/// 팝업 안의 버튼. 로그인 화면 버튼과 섞이지 않게 팝업 안에서만 찾는다 (취소가 앞, 확인이 뒤).
Finder _dialogButtons() => find.descendant(
  of: find.byType(AppDialog),
  matching: find.byType(AppButton),
);

String _path(ProviderContainer container) =>
    container.read(routerProvider).state.uri.path;

void main() {
  testWidgets('로그인 전에는 묻지 않는다', (tester) async {
    final container = await _open(tester, preferences: _Preferences());

    expect(_path(container), AppRoutes.login);
    expect(find.byType(AppDialog), findsNothing);
  });

  testWidgets('기존 사용자: 로그인하면 로그인 화면에 머물러 묻고, 답하면 홈으로 간다', (tester) async {
    final preferences = _Preferences();
    final container = await _open(tester, preferences: preferences);

    await container
        .read(sessionProvider.notifier)
        .signIn(const Session(accessToken: 'token'));
    await tester.pumpAndSettle();
    expect(_path(container), AppRoutes.login);
    expect(find.byType(AppDialog), findsOneWidget);

    await tester.tap(_dialogButtons().last);
    await tester.pumpAndSettle();

    expect(_path(container), AppRoutes.home);
    expect(find.byType(AppDialog), findsNothing);
    expect(preferences.stored.pushEnabled, isTrue);
  });

  testWidgets('새 사용자: 팝업을 먼저 묻고, 답한 뒤 약관 동의, 그다음 온보딩으로 간다', (tester) async {
    final container = await _open(tester, preferences: _Preferences());
    final session = container.read(sessionProvider.notifier);

    await session.signIn(
      const Session(accessToken: 'token', nextStep: NextStep.terms),
    );
    await tester.pumpAndSettle();
    expect(_path(container), AppRoutes.login);
    expect(find.byType(AppDialog), findsOneWidget);
    expect(find.byType(TermsAgreementSheet), findsNothing, reason: '팝업이 먼저다');

    await tester.tap(_dialogButtons().first); // 나중에
    await tester.pumpAndSettle();
    expect(_path(container), AppRoutes.login);
    expect(find.byType(AppDialog), findsNothing);
    expect(find.byType(TermsAgreementSheet), findsOneWidget);

    await session.updateNextStep(NextStep.profile);
    await tester.pumpAndSettle();

    expect(_path(container), AppRoutes.onboardingProfile);
    expect(find.byType(AppDialog), findsNothing);
  });

  testWidgets('이미 답한 새 사용자는 바로 약관 동의 시트를 본다', (tester) async {
    final container = await _open(
      tester,
      preferences: _Preferences(asked: true),
    );

    await container
        .read(sessionProvider.notifier)
        .signIn(const Session(accessToken: 'token', nextStep: NextStep.terms));
    await tester.pumpAndSettle();

    expect(_path(container), AppRoutes.login);
    expect(find.byType(AppDialog), findsNothing);
    expect(find.byType(TermsAgreementSheet), findsOneWidget);
  });

  testWidgets('이미 답한 사람은 로그인하면 바로 홈으로 간다', (tester) async {
    final container = await _open(
      tester,
      preferences: _Preferences(asked: true),
    );

    await container
        .read(sessionProvider.notifier)
        .signIn(const Session(accessToken: 'token'));
    await tester.pumpAndSettle();

    expect(_path(container), AppRoutes.home);
    expect(find.byType(AppDialog), findsNothing);
  });

  test('sessionRedirect: 답하기 전에는 로그인 화면에만 머물고 다른 화면은 평소대로다', () {
    const signedIn = AsyncData<Session?>(Session(accessToken: 'token'));

    expect(
      sessionRedirect(signedIn, AppRoutes.login, holdOnLogin: true),
      isNull,
    );
    expect(sessionRedirect(signedIn, AppRoutes.login), AppRoutes.home);
    expect(
      sessionRedirect(signedIn, AppRoutes.splash, holdOnLogin: true),
      AppRoutes.home,
      reason: '저장된 세션으로 켠 앱은 로그인 화면을 거치지 않는다',
    );
    expect(
      sessionRedirect(
        const AsyncData<Session?>(null),
        AppRoutes.home,
        holdOnLogin: true,
      ),
      AppRoutes.login,
    );
  });
}
