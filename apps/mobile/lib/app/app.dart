import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/models/next_step.dart';
import '../features/auth/models/session.dart';
import '../features/auth/presentation/view_models/session_view_model.dart';
import '../features/chat/presentation/providers/chat_room_alerts.dart';
import '../features/notifications/presentation/providers/notification_providers.dart';
import '../features/performances/presentation/providers/concert_creation_providers.dart';
import '../shared/theme/app_theme.dart';
import 'chat_composition.dart';
import 'concert_session_scope.dart';
import 'providers.dart';
import 'push_session_binding.dart';
import 'router.dart';
import 'routes.dart';
import 'startup_splash.dart';

/// 왼쪽 위 DEV 띠를 누르는 영역 (띠가 걸친 모서리 정사각형). 화면 크기와 무관한 dev 전용 값.
const _devBannerHitSize = 56.0;

class HighfiveApp extends ConsumerWidget {
  const HighfiveApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = ref.watch(appEnvProvider);
    final router = ref.watch(routerProvider);
    final pushAvailable = ref.watch(pushAvailableProvider);
    return MaterialApp.router(
      title: 'highfive',
      theme: AppTheme.appDefault,
      routerConfig: router,
      builder: (context, child) {
        // 기기의 글자 크기 설정을 따르지 않는다. 디자인 토큰 크기 그대로 보인다 (docs/design-tokens.md 글자).
        child = ConcertSessionScope(
          child: MediaQuery.withNoTextScaling(child: child!),
        );
        // 푸시 필터와 채팅 화면은 같은 계정의 방별 알림 설정을 읽는다.
        if (pushAvailable) child = PushSessionBinding(child: child);
        child = ProviderScope(
          overrides: [
            chatAlertAccountIdProvider.overrideWith((ref) {
              final session = ref.watch(sessionProvider);
              if (session.isLoading ||
                  session.hasError ||
                  session.value?.nextStep != NextStep.home ||
                  (env.isDev && env.chatFakeEnabled)) {
                return null;
              }
              final userId = session.value?.userId;
              return userId != null && ref.watch(chatSessionGateProvider)
                  ? userId
                  : null;
            }),
            concertCreationSessionProvider.overrideWith((ref) {
              final session = ref.watch(sessionProvider);
              return ref.watch(chatSessionGateProvider) &&
                      !session.isLoading &&
                      !session.hasError &&
                      session.value?.nextStep == NextStep.home
                  ? session.value
                  : null;
            }),
          ],
          child: child,
        );
        if (!env.isDev) return StartupSplash(child: child);
        // dev 빌드는 release 모드로도 배포하므로 DEBUG 배너와 별개로 표시한다.
        // DEV 띠를 길게 누르면 공통 위젯 모음을 연다.
        child = Stack(
          children: [
            Banner(
              message: 'DEV',
              location: BannerLocation.topStart,
              child: child,
            ),
            Positioned(
              top: 0,
              left: 0,
              width: _devBannerHitSize,
              height: _devBannerHitSize,
              child: GestureDetector(
                key: const ValueKey('app_devGalleryEntry'),
                behavior: HitTestBehavior.translucent,
                onLongPress: () => router.push(AppRoutes.devWidgets),
              ),
            ),
          ],
        );
        return StartupSplash(child: child);
      },
    );
  }
}
