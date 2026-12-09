import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/notification_failure.dart';
import '../../models/notification_preferences.dart';
import '../providers/notification_providers.dart';

/// 설정 > 알림 토글의 상태와 명령.
final notificationSettingsViewModelProvider =
    AsyncNotifierProvider.autoDispose<
      NotificationSettingsViewModel,
      NotificationSettingsState
    >(
      NotificationSettingsViewModel.new,
      retry: (_, _) => null,
      dependencies: [
        notificationPreferencesRepositoryProvider,
        pushServiceProvider,
        pushPreferenceRevisionProvider,
      ],
    );

/// 서버 설정과 OS 알림 권한.
class NotificationSettingsState {
  const NotificationSettingsState({
    required this.preferences,
    required this.permitted,
    this.saveFailed = false,
  });

  final NotificationPreferences preferences;

  /// OS 알림 권한. 꺼져 있으면 서버 값과 무관하게 모두 꺼진 것으로 보인다.
  final bool permitted;

  /// 저장하지 못해 서버 값으로 되돌렸다. 화면이 안내를 한 번 띄우고 [NotificationSettingsViewModel.saveFailureShown]을 부른다.
  final bool saveFailed;

  /// "푸시 알림 받기". 서버에 따로 없어 OS 권한이 있고 하나라도 켜져 있으면 켜진 것으로 보인다.
  bool get pushEnabled => permitted && preferences.anyOn;

  bool isOn(NotificationTopic topic) => pushEnabled && preferences.isOn(topic);

  NotificationSettingsState copyWith({
    NotificationPreferences? preferences,
    bool? permitted,
    bool? saveFailed,
  }) => NotificationSettingsState(
    preferences: preferences ?? this.preferences,
    permitted: permitted ?? this.permitted,
    saveFailed: saveFailed ?? this.saveFailed,
  );
}

class NotificationSettingsViewModel
    extends AsyncNotifier<NotificationSettingsState> {
  /// 저장을 차례로 보낸다. 빠르게 여러 번 눌러도 마지막 값이 마지막에 저장된다.
  Future<void> _saving = Future.value();

  /// 아직 응답을 받지 못한 저장 수. 0이 되면 서버가 돌려준 값을 보인다.
  var _pending = 0;

  /// 서버가 마지막으로 확인해 준 값. 저장이 실패하면 이 값으로 되돌린다.
  late NotificationPreferences _confirmed;

  @override
  Future<NotificationSettingsState> build() async {
    final repository = ref.watch(notificationPreferencesRepositoryProvider);
    final push = ref.watch(pushServiceProvider);
    final preferences = await repository.load();
    _confirmed = preferences;
    return NotificationSettingsState(
      preferences: preferences,
      permitted: await push.isPermitted(),
    );
  }

  /// "푸시 알림 받기".
  ///
  /// - 켤 때: OS 권한을 묻고, 거부돼 있으면 켜지 않고 false를 돌려준다.
  ///   서버 값이 모두 꺼져 있었으면 모두 켠다. 토큰을 다시 등록하게 알린다.
  /// - 끌 때: 서버 값을 모두 끈다 (서버가 푸시를 보내지 않는다).
  Future<bool> setPushEnabled(bool enabled) async {
    if (state.value == null) return true;
    if (enabled && !await ref.read(pushServiceProvider).requestPermission()) {
      return false;
    }
    if (!ref.mounted) return true;
    final current = state.value;
    if (current == null) return true;
    if (enabled && !current.permitted) {
      state = AsyncData(current.copyWith(permitted: true));
      ref.read(pushPreferenceRevisionProvider.notifier).bump();
    }
    if (enabled && current.preferences.anyOn) return true;
    await _save(NotificationPreferences.all(enabled: enabled));
    return true;
  }

  /// 종류별 토글. 푸시를 끈 동안은 바꾸지 않는다.
  Future<void> setTopic(NotificationTopic topic, bool enabled) async {
    final current = state.value;
    if (current == null || !current.pushEnabled) return;
    await _save(current.preferences.copyWith(topic: topic, enabled: enabled));
  }

  /// 저장 실패 안내를 띄웠다.
  void saveFailureShown() {
    final current = state.value;
    if (current == null || !current.saveFailed) return;
    state = AsyncData(current.copyWith(saveFailed: false));
  }

  /// 화면을 먼저 바꾸고 저장한다. 실패하면 서버가 마지막으로 확인해 준 값으로 되돌리고 안내한다.
  Future<void> _save(NotificationPreferences next) {
    final current = state.value;
    if (current == null || current.preferences == next) return Future.value();
    state = AsyncData(current.copyWith(preferences: next));
    _pending++;
    final repository = ref.read(notificationPreferencesRepositoryProvider);
    return _saving = _saving.then((_) async {
      try {
        final saved = await repository.save(next);
        _confirmed = saved;
        if (!ref.mounted || --_pending > 0) return;
        final latest = state.value;
        if (latest != null) {
          state = AsyncData(latest.copyWith(preferences: saved));
        }
      } catch (error) {
        if (!ref.mounted) return;
        _pending--;
        if (kDebugMode) debugPrint('[NotificationSettings] 저장 실패: $error');
        final latest = state.value;
        if (latest == null) return;
        // 탈퇴했거나 없는 회원이면 저장소가 로그아웃시킨다. 안내는 띄우지 않는다.
        final signingOut =
            error is NotificationFailure &&
            error.reason == NotificationFailureReason.userNotFound;
        state = AsyncData(
          latest.copyWith(preferences: _confirmed, saveFailed: !signingOut),
        );
      }
    });
  }

  /// 불러오지 못했을 때 "다시 시도".
  void refresh() => ref.invalidateSelf();
}
