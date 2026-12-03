import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/push/push_service.dart';
import 'package:highfive/features/notifications/data/repositories/notification_preferences_repository.dart';
import 'package:highfive/features/notifications/models/notification_preferences.dart';
import 'package:highfive/features/notifications/presentation/providers/notification_providers.dart';
import 'package:highfive/features/notifications/presentation/views/notification_permission_prompt.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/app_button.dart';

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

class _Push extends UnavailablePushService {
  _Push({required this.grant, this.alreadyPermitted = false});

  final bool grant;
  final bool alreadyPermitted;
  int requests = 0;

  @override
  Future<bool> requestPermission() async {
    requests++;
    return grant;
  }

  @override
  Future<bool> isPermitted() async => alreadyPermitted;
}

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required _Preferences preferences,
  required _Push push,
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
        home: const NotificationPermissionPrompt(child: Scaffold()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(NotificationPermissionPrompt)),
  );
}

void main() {
  testWidgets('허용을 누르면 OS 권한을 묻고 결과를 푸시 설정에 남긴다', (tester) async {
    final preferences = _Preferences();
    final push = _Push(grant: true);
    await _pump(tester, preferences: preferences, push: push);
    expect(find.byType(AppDialog), findsOneWidget);

    await tester.tap(find.byType(AppButton).last); // 허용
    await tester.pumpAndSettle();

    expect(push.requests, 1);
    expect(preferences.asked, isTrue);
    expect(preferences.stored.pushEnabled, isTrue);
  });

  testWidgets('나중에를 누르면 OS 권한을 묻지 않고 푸시를 끈다', (tester) async {
    final preferences = _Preferences();
    final push = _Push(grant: true);
    await _pump(tester, preferences: preferences, push: push);

    await tester.tap(find.byType(AppButton).first); // 나중에
    await tester.pumpAndSettle();

    expect(push.requests, 0);
    expect(preferences.asked, isTrue);
    expect(preferences.stored.pushEnabled, isFalse);
  });

  testWidgets('이미 물었거나 푸시를 연결하지 않은 앱이면 띄우지 않는다', (tester) async {
    await _pump(
      tester,
      preferences: _Preferences(asked: true),
      push: _Push(grant: true),
    );
    expect(find.byType(AppDialog), findsNothing);

    await _pump(
      tester,
      preferences: _Preferences(),
      push: _Push(grant: true),
      available: false,
    );
    expect(find.byType(AppDialog), findsNothing);
  });

  testWidgets('허용을 눌러도 OS가 거부하면 푸시를 끈다', (tester) async {
    final preferences = _Preferences();
    final push = _Push(grant: false);
    await _pump(tester, preferences: preferences, push: push);

    await tester.tap(find.byType(AppButton).last); // 허용
    await tester.pumpAndSettle();

    expect(push.requests, 1);
    expect(preferences.stored.pushEnabled, isFalse);
  });

  testWidgets('OS에서 이미 허용했으면 묻지 않는다', (tester) async {
    await _pump(
      tester,
      preferences: _Preferences(),
      push: _Push(grant: true, alreadyPermitted: true),
    );

    expect(find.byType(AppDialog), findsNothing);
  });

  testWidgets('답하면 푸시 설정이 바뀌었다고 알린다 (토큰 다시 맞추기)', (tester) async {
    final container = await _pump(
      tester,
      preferences: _Preferences(),
      push: _Push(grant: true),
    );
    expect(container.read(pushPreferenceRevisionProvider), 0);

    await tester.tap(find.byType(AppButton).last);
    await tester.pumpAndSettle();

    expect(container.read(pushPreferenceRevisionProvider), 1);
  });
}
