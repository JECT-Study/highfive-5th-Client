import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/notification_providers.dart';

/// 로그인 화면의 "알림을 받아볼까요?" (Figma 1965:11368). 상태는 답을 처리하는 중인지다.
final notificationPermissionViewModelProvider =
    NotifierProvider.autoDispose<NotificationPermissionViewModel, bool>(
      NotificationPermissionViewModel.new,
      dependencies: [
        notificationPreferencesRepositoryProvider,
        pushServiceProvider,
        pushPreferenceRevisionProvider,
      ],
    );

class NotificationPermissionViewModel extends Notifier<bool> {
  @override
  bool build() => false;

  /// 처음 한 번만 묻는다. 이미 OS에서 허용했으면 묻지 않는다.
  Future<bool> shouldAsk() async {
    final preferences = ref.read(notificationPreferencesRepositoryProvider);
    final push = ref.read(pushServiceProvider);
    if (await preferences.wasPermissionAsked()) return false;
    return !await push.isPermitted();
  }

  /// "허용"이면 OS 권한 창을 띄우고, 결과를 설정 > 푸시 알림 받기에 남긴다.
  /// "나중에"나 OS 거부면 푸시를 끄고 앱 안 알림 화면에만 쌓는다 (설정에서 다시 켤 수 있다).
  Future<void> answer({required bool allow}) async {
    if (state) return;
    state = true;
    final preferences = ref.read(notificationPreferencesRepositoryProvider);
    final push = ref.read(pushServiceProvider);
    try {
      await preferences.markPermissionAsked();
      final granted = allow && await push.requestPermission();
      final current = await preferences.load();
      await preferences.save(current.copyWith(pushEnabled: granted));
      if (ref.mounted) ref.read(pushPreferenceRevisionProvider.notifier).bump();
    } finally {
      if (ref.mounted) state = false;
    }
  }
}
