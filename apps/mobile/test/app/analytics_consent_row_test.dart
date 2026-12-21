import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/analytics_consent_row.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/core/analytics/analytics.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_selection_controls.dart';

class _ConsentAnalytics implements Analytics {
  _ConsentAnalytics({required this.enabled});

  bool enabled;
  bool acceptWrite = true;
  final answers = <bool>[];

  @override
  bool get available => true;

  @override
  Future<bool> isEnabled() async => enabled;

  @override
  Future<void> setEnabled(bool enabled) async {
    answers.add(enabled);
    if (acceptWrite) this.enabled = enabled;
  }

  @override
  Future<bool> shouldAskConsent() async => false;

  @override
  void track(String event, [Map<String, Object> properties = const {}]) {}

  @override
  void identify(String userId) {}

  @override
  void reset() {}
}

Future<void> _pump(WidgetTester tester, Analytics analytics) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [analyticsProvider.overrideWithValue(analytics)],
      child: MaterialApp(
        theme: AppTheme.appDefault,
        home: const Scaffold(body: AnalyticsConsentRow()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

AppToggle _toggle(WidgetTester tester) => tester.widget<AppToggle>(
  find.descendant(
    of: find.byKey(AnalyticsConsentRow.toggleKey),
    matching: find.byType(AppToggle),
  ),
);

void main() {
  testWidgets('SDK에 반영되지 않은 허용은 끔으로 되돌리고 다시 시도할 수 있다', (tester) async {
    final analytics = _ConsentAnalytics(enabled: false)..acceptWrite = false;
    await _pump(tester, analytics);
    await tester.tap(find.byType(AppToggle));
    await tester.pumpAndSettle();
    expect(_toggle(tester).checked, isFalse);
    analytics.acceptWrite = true;
    await tester.tap(find.byType(AppToggle));
    await tester.pumpAndSettle();
    expect(_toggle(tester).checked, isTrue);
    expect(analytics.answers, [true, true]);
  });

  testWidgets('분석을 쓰지 않는 빌드에서는 토글을 숨긴다', (tester) async {
    await _pump(tester, const NoopAnalytics());

    expect(find.byKey(AnalyticsConsentRow.toggleKey), findsNothing);
  });

  testWidgets('저장된 허용 여부를 보이고, 누르면 그 값으로 바꾼다', (tester) async {
    final analytics = _ConsentAnalytics(enabled: false);
    await _pump(tester, analytics);
    expect(_toggle(tester).checked, isFalse);

    await tester.tap(find.byType(AppToggle));
    await tester.pumpAndSettle();
    expect(analytics.answers, [true]);
    expect(_toggle(tester).checked, isTrue);

    await tester.tap(find.byType(AppToggle));
    await tester.pumpAndSettle();
    expect(analytics.answers, [true, false]);
    expect(_toggle(tester).checked, isFalse);
  });
}
