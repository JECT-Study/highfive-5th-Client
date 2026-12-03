import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../data/repositories/notification_preferences_repository.dart';
import '../../data/repositories/notification_repository.dart';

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
