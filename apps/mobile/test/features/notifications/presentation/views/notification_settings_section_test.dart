import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/push/push_service.dart';
import 'package:highfive/features/notifications/data/repositories/notification_preferences_repository.dart';
import 'package:highfive/features/notifications/models/notification_preferences.dart';
import 'package:highfive/features/notifications/presentation/providers/notification_providers.dart';
import 'package:highfive/features/notifications/presentation/views/notification_settings_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/app_selection_controls.dart';

class _Preferences implements NotificationPreferencesRepository {
  _Preferences(this.stored);

  NotificationPreferences stored;

  @override
  Future<NotificationPreferences> load() async => stored;

  @override
  Future<void> save(NotificationPreferences preferences) async =>
      stored = preferences;

  @override
  Future<bool> wasPermissionAsked() async => true;

  @override
  Future<void> markPermissionAsked() async {}
}

/// OS 알림 권한이 [permitted]인 기기.
class _Push extends UnavailablePushService {
  const _Push({required this.permitted});

  final bool permitted;

  @override
  Future<bool> requestPermission() async => permitted;

  @override
  Future<bool> isPermitted() async => permitted;
}

Future<void> _pump(
  WidgetTester tester,
  _Preferences preferences, {
  required bool permitted,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        notificationPreferencesRepositoryProvider.overrideWithValue(
          preferences,
        ),
        pushServiceProvider.overrideWithValue(_Push(permitted: permitted)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: SingleChildScrollView(child: NotificationSettingsSection()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _toggle(Key key) =>
    find.descendant(of: find.byKey(key), matching: find.byType(AppToggle));

void main() {
  testWidgets('OS가 거부하면 푸시를 켜지 않고 공통 토스트로 안내한다', (tester) async {
    final preferences = _Preferences(
      const NotificationPreferences(pushEnabled: false),
    );
    await _pump(tester, preferences, permitted: false);

    await tester.tap(_toggle(NotificationSettingsSection.pushKey));
    await tester.pumpAndSettle();

    expect(find.byType(AppNotice), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(preferences.stored.pushEnabled, isFalse);
  });

  testWidgets('푸시를 끄면 종류별 토글은 꺼진 채 누를 수 없다', (tester) async {
    final preferences = _Preferences(const NotificationPreferences());
    await _pump(tester, preferences, permitted: true);
    final chat = NotificationSettingsSection.topicKey(NotificationTopic.chat);
    expect(tester.widget<AppToggle>(_toggle(chat)).checked, isTrue);

    await tester.tap(_toggle(NotificationSettingsSection.pushKey));
    await tester.pumpAndSettle();

    final toggle = tester.widget<AppToggle>(_toggle(chat));
    expect(toggle.checked, isFalse);
    expect(toggle.onChanged, isNull);
    expect(find.byType(AppNotice), findsNothing);
    expect(preferences.stored.isOn(NotificationTopic.chat), isTrue);
  });
}
