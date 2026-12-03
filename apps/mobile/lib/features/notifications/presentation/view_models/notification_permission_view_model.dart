import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/notification_providers.dart';

/// "알림을 받아볼까요?" (Figma 1965:11368)를 아직 물어야 하는지.
///
/// - null: 확인 중 (앱을 켤 때 한 번 저장값·OS 권한을 읽는다)
/// - true: 물어야 한다. 로그인하면 라우터가 로그인 화면에 머물게 하고 팝업을 띄운다 (약관 동의는 답한 뒤)
/// - false: 이미 물었거나 OS에서 이미 허용·거부했거나 푸시를 연결하지 않은 앱이다
///
/// 앱이 켜져 있는 동안 라우터가 읽으므로 화면과 함께 사라지지 않는다.
final notificationPermissionViewModelProvider =
    NotifierProvider<NotificationPermissionViewModel, bool?>(
      NotificationPermissionViewModel.new,
      dependencies: [
        pushAvailableProvider,
        notificationPreferencesRepositoryProvider,
        pushServiceProvider,
        pushPreferenceRevisionProvider,
      ],
    );

class NotificationPermissionViewModel extends Notifier<bool?> {
  var _answering = false;

  @override
  bool? build() {
    if (!ref.watch(pushAvailableProvider)) return false;
    unawaited(_load());
    return null;
  }

  Future<void> _load() async {
    final preferences = ref.read(notificationPreferencesRepositoryProvider);
    final push = ref.read(pushServiceProvider);
    final bool shouldAsk;
    try {
      // OS가 이미 허용·거부했으면 물어도 OS 창이 뜨지 않으니 묻지 않는다.
      shouldAsk =
          !await preferences.wasPermissionAsked() &&
          await push.canRequestPermission();
    } on Object {
      // 읽지 못하면 묻지 않는다. 로그인을 막지 않는 쪽을 고른다.
      if (ref.mounted && state == null) state = false;
      return;
    }
    if (ref.mounted && state == null) state = shouldAsk;
  }

  /// "허용"이면 OS 권한 창을 띄우고, 결과를 설정 > 푸시 알림 받기에 남긴다.
  /// "나중에"나 OS 거부면 푸시를 끄고 앱 안 알림 화면에만 쌓는다 (설정에서 다시 켤 수 있다).
  /// 끝나면 false가 되어 라우터가 다음 화면으로 보낸다. 두 번 눌러도 한 번만 처리한다.
  Future<void> answer({required bool allow}) async {
    if (_answering || state != true) return;
    _answering = true;
    final preferences = ref.read(notificationPreferencesRepositoryProvider);
    final push = ref.read(pushServiceProvider);
    try {
      await preferences.markPermissionAsked();
      final granted = allow && await push.requestPermission();
      final current = await preferences.load();
      await preferences.save(current.copyWith(pushEnabled: granted));
      if (ref.mounted) ref.read(pushPreferenceRevisionProvider.notifier).bump();
    } finally {
      _answering = false;
      // 저장이 실패해도 로그인 화면에 갇히지 않게 닫는다.
      if (ref.mounted) state = false;
    }
  }
}
