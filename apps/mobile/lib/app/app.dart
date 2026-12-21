import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/models/next_step.dart';
import '../features/auth/presentation/view_models/session_view_model.dart';
import '../features/bands/presentation/providers/band_providers.dart';
import '../features/notifications/presentation/providers/notification_providers.dart';
import '../features/performances/presentation/providers/concert_creation_providers.dart';
import '../shared/theme/app_colors.dart';
import '../shared/theme/app_spacing.dart';
import '../shared/theme/app_theme.dart';
import '../shared/theme/app_typography.dart';
import 'analytics_session_binding.dart';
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
      debugShowCheckedModeBanner: false,
      theme: AppTheme.appDefault,
      routerConfig: router,
      builder: (context, child) {
        // 기기의 글자 크기 설정을 따르지 않는다. 디자인 토큰 크기 그대로 보인다 (docs/design-tokens.md 글자).
        child = ConcertSessionScope(
          // 밝은 QR 스캐너를 닫으면 검색과 이전 화면의 상태바도 앱 테마로 돌아온다.
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: Theme.of(context).brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: MediaQuery.withNoTextScaling(child: child!),
          ),
        );
        if (pushAvailable) child = PushSessionBinding(child: child);
        child = AnalyticsSessionBinding(child: child);
        child = ProviderScope(
          overrides: [
            bandInviteUriProvider.overrideWithValue(
              (code) => AppRoutes.bandInviteUri(env.ticketWebHost, code),
            ),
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
        // DEV 띠만 안전 영역을 따르고 라우터의 배경과 모달은 화면 전체를 채운다.
        child = Stack(
          fit: StackFit.expand,
          children: [
            child,
            SafeArea(
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: _DevBanner(
                  onLongPress: () => router.push(AppRoutes.devWidgets),
                ),
              ),
            ),
          ],
        );
        return StartupSplash(child: child);
      },
    );
  }
}

class _DevBanner extends StatelessWidget {
  const _DevBanner({required this.onLongPress});

  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    // 띠는 앱바의 뒤로 아이콘과 겹치지 않게 모서리로 당긴다.
    // 일반 탭은 아래 버튼으로 보내고 긴 누르기 영역은 그대로 둔다.
    final ltr = Directionality.of(context) == TextDirection.ltr;
    return SizedBox.square(
      dimension: _devBannerHitSize,
      child: GestureDetector(
        key: const ValueKey('app_devGalleryEntry'),
        behavior: HitTestBehavior.translucent,
        onLongPress: onLongPress,
        child: ClipRect(
          child: Transform.translate(
            offset: Offset(
              ltr ? -AppSpacing.x3 : AppSpacing.x3,
              -AppSpacing.x3,
            ),
            child: Banner(
              message: 'DEV',
              textStyle: context.textStyles.tag1.copyWith(
                color: context.colors.staticWhite,
              ),
              location: BannerLocation.topStart,
            ),
          ),
        ),
      ),
    );
  }
}
