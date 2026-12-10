import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/push/push_service.dart';
import '../../data/repositories/notification_preferences_repository.dart';
import '../../data/repositories/notification_repository.dart';
import '../../data/repositories/push_token_repository.dart';

/// 기본 앱은 서버 목록, dev 예시 모드는 합성 알림을 넣은 메모리 목록을 `app/di.dart`가 등록한다.
final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => getIt<NotificationRepository>(),
  dependencies: const [],
);

/// `오늘 · 이번 주 · 이전`을 나눌 때 쓰는 지금 시각. 테스트는 overrides로 고정한다.
final notificationClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
  dependencies: const [],
);

/// 설정 > 알림 토글 저장소. 지금은 기기 저장 구현을 `app/di.dart`가 등록한다.
final notificationPreferencesRepositoryProvider =
    Provider<NotificationPreferencesRepository>(
      (ref) => getIt<NotificationPreferencesRepository>(),
      dependencies: const [],
    );

/// 푸시 권한·토큰·수신. Firebase를 시작하지 못했으면 아무 일도 하지 않는 구현이다.
final pushServiceProvider = Provider<PushService>(
  (ref) => getIt<PushService>(),
  dependencies: const [],
);

final pushTokenRepositoryProvider = Provider<PushTokenRepository>(
  (ref) => getIt<PushTokenRepository>(),
  dependencies: const [],
);

/// 푸시(Firebase·DI)를 연결한 앱인지. `main.dart`만 true로 바꾼다.
/// false면 알림 허용 팝업과 푸시 연결을 건너뛴다 (테스트·Firebase 없이 띄운 화면).
final pushAvailableProvider = Provider<bool>(
  (ref) => false,
  dependencies: const [],
);

/// 서버 알림이 바뀌었을 수 있다 (앱을 켜 둔 동안 받은 푸시, 앱으로 돌아옴).
/// 열려 있는 알림 화면은 고른 칩을 두고 첫 페이지를 다시 읽는다 (`app/push_session_binding.dart`가 올린다).
final notificationRevisionProvider =
    NotifierProvider<NotificationRevision, int>(
      NotificationRevision.new,
      dependencies: const [],
    );

class NotificationRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

/// 홈 종 점에 쓰는 서버의 안 읽은 알림 수. 새 알림 신호가 오거나 읽음이 바뀌면 다시 읽는다.
/// 읽지 못하면 점을 숨긴다(0).
final notificationUnreadCountProvider = FutureProvider.autoDispose<int>(
  (ref) async {
    ref.watch(notificationRevisionProvider);
    final repository = ref.watch(notificationRepositoryProvider);
    final changes = repository.readChanges.listen((_) => ref.invalidateSelf());
    ref.onDispose(changes.cancel);
    try {
      return await repository.fetchUnreadCount();
    } catch (error) {
      if (kDebugMode) debugPrint('[NotificationUnreadCount] 실패: $error');
      return 0;
    }
  },
  retry: (_, _) => null,
  dependencies: [notificationRepositoryProvider, notificationRevisionProvider],
);

/// 푸시 설정(허용 팝업 답·설정 > 푸시 알림 받기)이 바뀐 횟수.
/// 바뀌면 로그인 중인 앱이 토큰을 다시 등록하거나 해제한다 (`app/push_session_binding.dart`).
final pushPreferenceRevisionProvider =
    NotifierProvider<PushPreferenceRevision, int>(
      PushPreferenceRevision.new,
      dependencies: const [],
    );

class PushPreferenceRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}
