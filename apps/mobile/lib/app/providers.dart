import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/analytics/analytics.dart';
import '../core/di/locator.dart';
import '../features/auth/models/session.dart';
import '../features/auth/presentation/view_models/session_view_model.dart';
import '../features/chat/data/repositories/chat_repository.dart';
import '../features/feeds/data/repositories/feed_repository.dart';
import '../features/notifications/data/repositories/notification_repository.dart';
import '../features/performances/data/repositories/concert_management_repository.dart';
import '../features/schedules/data/repositories/schedule_repository.dart';
import 'env.dart';

/// 앱 전역에서 쓰는 연결 Provider. 기능별 연결 Provider는
/// `features/<feature>/presentation/providers/`에 둔다.
///
/// View·ViewModel은 getIt 대신 연결 Provider를 watch/read 한다.
/// 테스트는 `ProviderScope(overrides: [...])`로 바꿔 끼우고 전역 getIt 등록에 기대지 않는다.
final appEnvProvider = Provider<AppEnv>((ref) => getIt<AppEnv>());

/// 사용 분석. `main.dart`만 Mixpanel 구현으로 바꾼다. 테스트는 아무것도 보내지 않는다.
final analyticsProvider = Provider<Analytics>((ref) => const NoopAnalytics());

/// 설정 > 앱 버전. 스토어에 올린 빌드 이름(pubspec `version`의 앞부분)이다.
final appVersionProvider = FutureProvider<String>(
  (ref) async => (await PackageInfo.fromPlatform()).version,
);

/// 현재 로그인 세션의 사용자 ID를 채팅 저장소에 한 번 전달한다.
final chatRepositoryFactoryProvider = Provider<ChatRepository Function()>((
  ref,
) {
  final viewerUserId = ref.watch(sessionProvider).asData?.value?.userId;
  return () => getIt<ChatRepository>(param1: viewerUserId);
});

/// 인증 기능을 수정하지 않고 기존 세션 수명을 구독한다. 토큰은 저장·로그하지 않는다.
final sessionConcertRepositoryProvider = Provider<ConcertManagementRepository>((
  ref,
) {
  final token = sessionProvider.select(
    (state) =>
        state.isLoading || state.hasError ? null : state.value?.accessToken,
  );
  ref.watch(token);
  final repository = getIt<ConcertManagementRepository>();
  ref.listen(token, (previous, next) {
    if (previous != next) repository.endSession();
  });
  ref.onDispose(repository.endSession);
  return repository;
});

/// 알림 목록을 로그인 세션 하나에 한정한다. 계정이 바뀌면 새 목록을 만들어 이전 계정의 알림·읽음 상태가 남지 않는다.
final sessionNotificationRepositoryProvider = Provider<NotificationRepository>((
  ref,
) {
  ref.watch(
    sessionProvider.select(
      (state) =>
          state.isLoading || state.hasError ? null : state.value?.accessToken,
    ),
  );
  return getIt<NotificationRepository>();
});

/// 일정 저장소. 로그인 세션이 바뀌면 다시 만들어 이전 계정의 일정 화면 상태를 함께 버린다.
final sessionScheduleRepositoryProvider = Provider<ScheduleRepository>((ref) {
  ref.watch(
    sessionProvider.select(
      (state) =>
          state.isLoading || state.hasError ? null : state.value?.accessToken,
    ),
  );
  return getIt<ScheduleRepository>();
});

/// 피드 저장소. 로그인 세션이 바뀌면 다시 만들어 이전 계정의 피드 화면 상태를 함께 버린다.
final sessionFeedRepositoryProvider = Provider<FeedRepository>((ref) {
  ref.watch(
    sessionProvider.select(
      (state) =>
          state.isLoading || state.hasError ? null : state.value?.accessToken,
    ),
  );
  return getIt<FeedRepository>();
});
