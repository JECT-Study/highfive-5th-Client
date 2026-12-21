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
class SessionReplayHost extends StatelessWidget {
  const SessionReplayHost({
    super.key,
    required this.analytics,
    required this.child,
  });

  final Analytics analytics;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (analytics) {
    MixpanelAnalytics(:final replay) =>
      ValueListenableBuilder<MixpanelSessionReplay?>(
        valueListenable: replay,
        builder: (_, instance, child) =>
            MixpanelSessionReplayWidget(instance: instance, child: child!),
        child: child,
      ),
    _ => child,
  };
}
