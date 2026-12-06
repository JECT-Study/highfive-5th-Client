import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/my_page/presentation/views/settings_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/list/notification_row.dart';

Future<void> _pump(
  WidgetTester tester, {
  VoidCallback? onSignOut,
  String? appVersion,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: SettingsView(
        onBack: () {},
        onSignOut: onSignOut ?? () {},
        notifications: const SizedBox(key: ValueKey('notifications')),
        appVersion: appVersion,
      ),
    ),
  );
}

void main() {
  testWidgets('알림 묶음과 앱 버전을 보인다', (tester) async {
    await _pump(tester, appVersion: '0.1.0');

    expect(find.byKey(const ValueKey('notifications')), findsOneWidget);
    final version = tester.widget<NotificationSettingRow>(
      find.byKey(SettingsView.versionKey),
    );
    expect(version.value, 'v0.1.0');
  });

  testWidgets('로그아웃은 확인을 누를 때만 onSignOut을 부른다', (tester) async {
    var signOuts = 0;
    await _pump(tester, onSignOut: () => signOuts++);
    await tester.scrollUntilVisible(find.byKey(SettingsView.signOutKey), 100);

    await tester.tap(find.byKey(SettingsView.signOutKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AppButton).first); // 취소
    await tester.pumpAndSettle();
    expect(signOuts, 0);

    await tester.tap(find.byKey(SettingsView.signOutKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AppButton).last); // 로그아웃
    await tester.pumpAndSettle();
    expect(signOuts, 1);
  });
}
