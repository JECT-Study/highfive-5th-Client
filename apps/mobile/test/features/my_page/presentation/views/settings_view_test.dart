import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/auth/models/social_provider.dart';
import 'package:highfive/features/my_page/presentation/views/settings_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/list/notification_row.dart';

Future<void> _pump(
  WidgetTester tester, {
  VoidCallback? onSignOut,
  VoidCallback? onOpenTerms,
  VoidCallback? onOpenPrivacy,
  SocialProvider? loginProvider,
  String? appVersion,
  Future<bool> Function(String)? openMail,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: SettingsView(
        onBack: () {},
        onSignOut: onSignOut ?? () {},
        onOpenTerms: onOpenTerms ?? () {},
        onOpenPrivacy: onOpenPrivacy ?? () {},
        notifications: const SizedBox(key: ValueKey('notifications')),
        withdrawal: const SizedBox(key: ValueKey('withdrawal')),
        loginProvider: loginProvider,
        appVersion: appVersion,
        openMail: openMail ?? (_) async => true,
      ),
    ),
  );
}

Future<void> _tapRow(WidgetTester tester, Finder row) async {
  await tester.scrollUntilVisible(row, 100);
  await tester.tap(row);
  await tester.pumpAndSettle();
}

Finder _rowTitled(String title) => find.byWidgetPredicate(
  (widget) => widget is NotificationSettingRow && widget.title == title,
);

void main() {
  testWidgets('알림 묶음과 앱 버전을 보인다', (tester) async {
    await _pump(tester, appVersion: '0.1.0');

    expect(find.byKey(const ValueKey('notifications')), findsOneWidget);
    final version = tester.widget<NotificationSettingRow>(
      find.byKey(SettingsView.versionKey),
    );
    expect(version.value, 'v0.1.0');
  });

  testWidgets('로그인 계정은 로그인한 소셜 계정을 보이고, 모르면 줄을 숨긴다', (tester) async {
    await _pump(tester, loginProvider: SocialProvider.kakao);
    final row = tester.widget<NotificationSettingRow>(
      find.byKey(SettingsView.loginAccountKey),
    );
    expect(row.value, SettingsView.providerLabel(SocialProvider.kakao));

    await _pump(tester);
    expect(find.byKey(SettingsView.loginAccountKey), findsNothing);
  });

  testWidgets('이용약관·개인정보 처리방침 줄은 각자의 화면을 연다', (tester) async {
    final opened = <String>[];
    await _pump(
      tester,
      onOpenTerms: () => opened.add('terms'),
      onOpenPrivacy: () => opened.add('privacy'),
    );

    await _tapRow(tester, _rowTitled('이용약관'));
    await _tapRow(tester, _rowTitled('개인정보 처리방침'));

    expect(opened, ['terms', 'privacy']);
  });

  testWidgets('문의하기는 운영자 메일로 메일 앱을 연다', (tester) async {
    final addresses = <String>[];
    await _pump(
      tester,
      openMail: (address) async {
        addresses.add(address);
        return true;
      },
    );

    await _tapRow(tester, find.byKey(SettingsView.contactKey));

    expect(addresses, [SettingsView.supportEmail]);
    expect(find.byType(AppNotice), findsNothing);
  });

  testWidgets('메일 앱을 열지 못하면 주소를 복사하고 안내한다', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _pump(tester, openMail: (_) async => false);

    await _tapRow(tester, find.byKey(SettingsView.contactKey));

    expect(copied, SettingsView.supportEmail);
    expect(find.byType(AppNotice), findsOneWidget);
  });

  testWidgets('탈퇴하기 줄은 로그아웃 아래에 보인다', (tester) async {
    await _pump(tester);
    final withdrawal = find.byKey(const ValueKey('withdrawal'));
    await tester.scrollUntilVisible(withdrawal, 100);

    expect(
      tester.getTopLeft(withdrawal).dy,
      greaterThan(tester.getTopLeft(find.byKey(SettingsView.signOutKey)).dy),
    );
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
