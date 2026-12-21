import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mixpanel_flutter_session_replay/mixpanel_flutter_session_replay.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/analytics/analytics.dart';
import '../core/analytics/mixpanel_analytics.dart';
import 'env.dart';

/// Mixpanel 분석을 시작한다. 토큰이 없거나 시작하지 못하면 아무것도 보내지 않고 앱은 그대로 뜬다.
Future<Analytics> startAnalytics(AppEnv env) async {
  if (env.mixpanelToken.isEmpty) return const NoopAnalytics();
  try {
    return await MixpanelAnalytics.init(
      env.mixpanelToken,
      SharedPreferencesAsync(),
    );
  } catch (error) {
    if (kDebugMode) debugPrint('[Analytics] 시작 실패: ${error.runtimeType}');
    return const NoopAnalytics();
  }
}

/// 앱 전체를 세션 녹화로 감싼다. 사용자가 허용해 녹화를 시작하면 그때부터 담는다.
/// 분석이 꺼진 빌드(dev)면 [child]를 그대로 둔다.
class SessionReplayHost extends StatefulWidget {
  const SessionReplayHost({
    super.key,
    required this.analytics,
    required this.child,
    this.wrap = _wrap,
  });

  final Analytics analytics;
  final Widget child;
  final Widget Function(MixpanelSessionReplay?, Widget) wrap;

  static Widget _wrap(MixpanelSessionReplay? instance, Widget child) =>
      MixpanelSessionReplayWidget(instance: instance, child: child);

  @override
  State<SessionReplayHost> createState() => _SessionReplayHostState();
}

class _SessionReplayHostState extends State<SessionReplayHost>
    with WidgetsBindingObserver {
  // 녹화가 시작·종료될 때 SDK가 child 위의 위젯을 추가·제거해도 같은
  // ProviderScope와 라우터를 재배치한다. 키는 호스트 수명 동안만 유지한다.
  final _appKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncForeground(WidgetsBinding.instance.lifecycleState);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _syncForeground(state);

  void _syncForeground(AppLifecycleState? state) {
    if (widget.analytics case final MixpanelAnalytics analytics) {
      if (state == AppLifecycleState.resumed) {
        analytics.onForeground();
      } else {
        analytics.onBackground();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final analytics = widget.analytics;
    if (analytics is! MixpanelAnalytics) return widget.child;
    return ValueListenableBuilder<MixpanelSessionReplay?>(
      valueListenable: analytics.replay,
      builder: (_, instance, child) => widget.wrap(instance, child!),
      child: KeyedSubtree(key: _appKey, child: widget.child),
    );
  }
}
