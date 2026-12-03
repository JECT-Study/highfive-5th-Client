import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/notification_preferences.dart';
import '../providers/notification_providers.dart';

/// 설정 > 알림 토글의 상태와 명령.
final notificationSettingsViewModelProvider =
    AsyncNotifierProvider.autoDispose<
      NotificationSettingsViewModel,
      NotificationPreferences
    >(
      NotificationSettingsViewModel.new,
      retry: (_, _) => null,
      dependencies: [notificationPreferencesRepositoryProvider],
    );

class NotificationSettingsViewModel
    extends AsyncNotifier<NotificationPreferences> {
  /// 저장을 차례로 보낸다. 빠르게 여러 번 눌러도 마지막 값이 마지막에 저장된다.
  Future<void> _saving = Future.value();

  @override
  Future<NotificationPreferences> build() =>
      ref.watch(notificationPreferencesRepositoryProvider).load();

  /// "푸시 알림 받기".
  Future<void> setPushEnabled(bool enabled) =>
      _update((current) => current.copyWith(pushEnabled: enabled));

  /// 종류별 토글. 푸시를 끈 동안은 바꾸지 않는다.
  Future<void> setTopic(NotificationTopic topic, bool enabled) => _update(
    (current) => current.pushEnabled
        ? current.copyWith(topic: topic, topicEnabled: enabled)
        : current,
  );

  /// 화면을 먼저 바꾸고 저장한다. 저장이 실패하면 저장소 값으로 되돌린다.
  Future<void> _update(
    NotificationPreferences Function(NotificationPreferences) change,
  ) {
    final current = state.value;
    if (current == null) return Future.value();
    final next = change(current);
    if (identical(next, current)) return Future.value();
    state = AsyncData(next);
    final repository = ref.read(notificationPreferencesRepositoryProvider);
    return _saving = _saving.then((_) async {
      try {
        await repository.save(next);
      } catch (_) {
        if (ref.mounted) ref.invalidateSelf();
      }
    });
  }
}
