import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/push/push_service.dart';
import 'package:highfive/features/notifications/data/repositories/notification_preferences_repository.dart';
import 'package:highfive/features/notifications/models/notification_preferences.dart';
import 'package:highfive/features/notifications/presentation/providers/notification_providers.dart';
import 'package:highfive/features/notifications/presentation/view_models/notification_permission_view_model.dart';
import 'package:highfive/features/notifications/presentation/views/notification_permission_prompt.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';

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

/// [decided]면 OS가 이미 허용·거부한 기기다.
class _Push extends UnavailablePushService {
  _Push({required this.grant, this.alreadyPermitted = false, bool? decided})
    : decided = decided ?? alreadyPermitted;

  final bool grant;
  final bool alreadyPermitted;
  final bool decided;
  int requests = 0;

  @override
  Future<bool> requestPermission() async {
    requests++;
    return grant;
  }

  @override
  Future<bool> isPermitted() async => alreadyPermitted;

  @override
  Future<bool> canRequestPermission() async => !decided;
}

/// [ready]는 로그인에 성공했는지다. 바꾸려면 다시 부른다.
Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required _Preferences preferences,
  required _Push push,
  bool ready = true,
  bool available = true,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        pushAvailableProvider.overrideWithValue(available),
        notificationPreferencesRepositoryProvider.overrideWithValue(
          preferences,
        ),
        pushServiceProvider.overrideWithValue(push),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: NotificationPermissionPrompt(
          ready: ready,
          child: const Scaffold(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(NotificationPermissionPrompt)),
  );
}

Future<void> _tapAllow(WidgetTester tester) async {
  await tester.tap(find.byType(AppButton).last);
  await tester.pumpAndSettle();
}

Future<void> _tapLater(WidgetTester tester) async {
  await tester.tap(find.byType(AppButton).first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('허용을 누르면 OS 권한을 묻고 결과를 남긴 뒤 다시 묻지 않는다', (tester) async {
    final preferences = _Preferences();
    final push = _Push(grant: true);
    final container = await _pump(tester, preferences: preferences, push: push);
    expect(find.byType(AppDialog), findsOneWidget);
    expect(container.read(notificationPermissionViewModelProvider), isTrue);

    await _tapAllow(tester);

    expect(push.requests, 1);
    expect(preferences.asked, isTrue);
    expect(preferences.stored.pushEnabled, isTrue);
    expect(container.read(notificationPermissionViewModelProvider), isFalse);
    expect(find.byType(AppDialog), findsNothing);
  });

  testWidgets('나중에를 누르면 OS 권한을 묻지 않고 푸시를 끈다', (tester) async {
    final preferences = _Preferences();
    final push = _Push(grant: true);
    await _pump(tester, preferences: preferences, push: push);

    await _tapLater(tester);

    expect(push.requests, 0);
    expect(preferences.asked, isTrue);
    expect(preferences.stored.pushEnabled, isFalse);
  });

  testWidgets('허용을 눌러도 OS가 거부하면 푸시를 끈다', (tester) async {
    final preferences = _Preferences();
    final push = _Push(grant: false);
    await _pump(tester, preferences: preferences, push: push);

    await _tapAllow(tester);

    expect(push.requests, 1);
    expect(preferences.stored.pushEnabled, isFalse);
  });

  testWidgets('로그인하기 전에는 띄우지 않고, 로그인하면 띄운다', (tester) async {
    final preferences = _Preferences();
    final push = _Push(grant: true);
    final container = await _pump(
      tester,
      preferences: preferences,
      push: push,
      ready: false,
    );
    expect(find.byType(AppDialog), findsNothing);
    expect(container.read(notificationPermissionViewModelProvider), isTrue);

    await _pump(tester, preferences: preferences, push: push);

    expect(find.byType(AppDialog), findsOneWidget);
  });

  for (final (name, preferences, push, available) in [
    ('이미 물었으면', _Preferences(asked: true), _Push(grant: true), true),
    (
      'OS에서 이미 허용했으면',
      _Preferences(),
      _Push(grant: true, alreadyPermitted: true),
      true,
    ),
    ('푸시를 연결하지 않은 앱이면', _Preferences(), _Push(grant: true), false),
    (
      'iOS 설정에서 이미 거부했으면',
      _Preferences(),
      _Push(grant: false, decided: true),
      true,
    ),
  ]) {
    testWidgets('$name 묻지 않고 바로 다음으로 보낸다', (tester) async {
      final container = await _pump(
        tester,
        preferences: preferences,
        push: push,
        available: available,
      );

      expect(find.byType(AppDialog), findsNothing);
      expect(container.read(notificationPermissionViewModelProvider), isFalse);
    });
  }

  testWidgets('답하면 푸시 설정이 바뀌었다고 알린다 (토큰 다시 맞추기)', (tester) async {
    final container = await _pump(
      tester,
      preferences: _Preferences(),
      push: _Push(grant: true),
    );
    expect(container.read(pushPreferenceRevisionProvider), 0);

    await _tapAllow(tester);

    expect(container.read(pushPreferenceRevisionProvider), 1);
  });
}
