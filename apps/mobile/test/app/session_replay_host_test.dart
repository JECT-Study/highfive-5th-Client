import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/analytics_setup.dart';
import 'package:highfive/core/analytics/mixpanel_analytics.dart';
import 'package:mixpanel_flutter_session_replay/mixpanel_flutter_session_replay.dart';

class _Replay extends Fake implements MixpanelSessionReplay {}

class _Analytics extends Fake implements MixpanelAnalytics {
  @override
  final replay = ValueNotifier<MixpanelSessionReplay?>(null);
  int foregrounds = 0;

  @override
  void onForeground() => foregrounds++;
  @override
  void onBackground() {}
}

void main() {
  testWidgets('녹화 연결·분리 후에도 같은 세션 컨테이너와 열어 둔 상세 경로를 유지한다', (tester) async {
    final analytics = _Analytics();
    addTearDown(analytics.replay.dispose);
    await tester.pumpWidget(
      SessionReplayHost(
        analytics: analytics,
        // SDK와 같이 인스턴스가 있을 때만 다른 부모 아래로 옮긴다.
        wrap: (instance, child) => instance == null
            ? child
            : Listener(key: ObjectKey(instance), child: child),
        child: const ProviderScope(child: MaterialApp(home: SizedBox())),
      ),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    final container = ProviderScope.containerOf(
      navigator.context,
      listen: false,
    );
    final route = MaterialPageRoute<void>(builder: (_) => const Placeholder());
    final popped = navigator.push(route);
    await tester.pumpAndSettle();
    for (final replay in [_Replay(), null, _Replay()]) {
      analytics.replay.value = replay;
      await tester.pumpAndSettle();
      expect(find.byType(Placeholder), findsOneWidget);
      expect(
        tester.state<NavigatorState>(find.byType(Navigator)),
        same(navigator),
      );
      expect(
        ProviderScope.containerOf(navigator.context, listen: false),
        same(container),
      );
      expect(route.isCurrent, isTrue);
    }
    navigator.pop();
    await tester.pumpAndSettle();
    await popped;
  });

  testWidgets('앱 복귀는 사용 중인 호스트에만 전달한다', (tester) async {
    final analytics = _Analytics();
    addTearDown(analytics.replay.dispose);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(
      SessionReplayHost(analytics: analytics, child: const SizedBox()),
    );
    final atMount = analytics.foregrounds;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(analytics.foregrounds, atMount + 1);
    await tester.pumpWidget(const SizedBox());
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(analytics.foregrounds, atMount + 1);
  });
}
