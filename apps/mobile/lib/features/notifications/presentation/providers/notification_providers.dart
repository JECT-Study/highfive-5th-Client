import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/push/push_service.dart';
import '../../data/repositories/notification_preferences_repository.dart';
import '../../data/repositories/notification_repository.dart';
import '../../data/repositories/push_token_repository.dart';

/// 기본 앱은 빈 메모리 목록, dev 예시 모드는 합성 알림을 넣은 목록을 `app/di.dart`가 등록한다.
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
