import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/push/push_service.dart';
import 'package:highfive/features/notifications/models/notification_failure.dart';
import 'package:highfive/features/notifications/models/notification_preferences.dart';
import 'package:highfive/features/notifications/presentation/providers/notification_providers.dart';
import 'package:highfive/features/notifications/presentation/views/notification_settings_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/app_selection_controls.dart';

import '../../fake_notification_preferences_repository.dart';

typedef _Preferences = FakeNotificationPreferencesRepository;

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
      stored: NotificationPreferences.all(enabled: false),
    );
    await _pump(tester, preferences, permitted: false);

    await tester.tap(_toggle(NotificationSettingsSection.pushKey));
    await tester.pumpAndSettle();

    expect(find.byType(AppNotice), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(preferences.saved, isEmpty);
  });

  testWidgets('푸시를 끄면 종류별 토글은 꺼진 채 누를 수 없다', (tester) async {
    final preferences = _Preferences();
    await _pump(tester, preferences, permitted: true);
    final chat = NotificationSettingsSection.topicKey(NotificationTopic.chat);
    expect(tester.widget<AppToggle>(_toggle(chat)).checked, isTrue);

    await tester.tap(_toggle(NotificationSettingsSection.pushKey));
    await tester.pumpAndSettle();

    final toggle = tester.widget<AppToggle>(_toggle(chat));
    expect(toggle.checked, isFalse);
    expect(toggle.onChanged, isNull);
    expect(find.byType(AppNotice), findsNothing);
    expect(preferences.stored, NotificationPreferences.all(enabled: false));
  });

  testWidgets('저장하지 못하면 토글을 되돌리고 공통 토스트로 안내한다', (tester) async {
    final preferences = _Preferences()
      ..saveError = const NotificationFailure(
        NotificationFailureReason.network,
      );
    await _pump(tester, preferences, permitted: true);
    final chat = NotificationSettingsSection.topicKey(NotificationTopic.chat);

    await tester.tap(_toggle(chat));
    await tester.pump();

    expect(find.byType(AppNotice), findsOneWidget);
    expect(tester.widget<AppToggle>(_toggle(chat)).checked, isTrue);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('불러오지 못하면 다시 시도 줄을 보이고, 누르면 다시 읽는다', (tester) async {
    final preferences = _Preferences()
      ..loadError = const NotificationFailure(
        NotificationFailureReason.network,
      );
    await _pump(tester, preferences, permitted: true);
    expect(find.byKey(NotificationSettingsSection.pushKey), findsNothing);

    preferences.loadError = null;
    await tester.tap(find.byKey(NotificationSettingsSection.retryKey));
    await tester.pumpAndSettle();

    expect(find.byKey(NotificationSettingsSection.retryKey), findsNothing);
    expect(
      tester
          .widget<AppToggle>(_toggle(NotificationSettingsSection.pushKey))
          .checked,
      isTrue,
    );
  });
}
