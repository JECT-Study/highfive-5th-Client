import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';

import 'app/analytics_setup.dart';
import 'app/app.dart';
import 'app/di.dart';
import 'app/env.dart';
import 'app/firebase_setup.dart';
import 'app/providers.dart';
import 'features/notifications/presentation/providers/notification_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final env = AppEnv.fromEnvironment();
  await KakaoSdk.init(nativeAppKey: env.kakaoNativeAppKey);
  final pushReady = await initializeFirebase(env);
  setupDi(env, pushReady: pushReady);
  await clearSessionIfReinstalled();
  final analytics = await startAnalytics(env);
  runApp(
    SessionReplayHost(
      analytics: analytics,
      child: ProviderScope(
        overrides: [
          pushAvailableProvider.overrideWithValue(true),
          analyticsProvider.overrideWithValue(analytics),
        ],
        child: const HighfiveApp(),
      ),
    ),
  );
}
