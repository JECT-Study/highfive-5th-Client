import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/push/push_service.dart';
import '../features/auth/models/next_step.dart';
import '../features/auth/presentation/view_models/session_view_model.dart';
import '../features/chat/presentation/providers/chat_room_alerts.dart';
import '../features/notifications/presentation/providers/notification_providers.dart';
import 'providers.dart';
import 'router.dart';
import 'routes.dart';

/// 로그인 세션과 푸시를 잇는다. `main.dart`의 앱에서만 켠다 (테스트는 Firebase가 없다).
///
/// - 로그인하면 푸시 토큰을 서버에 등록하고, 바뀌면 다시 등록한다.
/// - 푸시 설정을 켜면 다시 등록하고, 끄면 해제·삭제한다.
/// - 로그아웃하면 토큰을 해제·삭제해 이전 계정의 푸시가 이 기기로 오지 않게 한다.
///   해제 뒤 늦게 끝난 등록 결과는 버린다.
/// - 푸시를 받으면 알림 화면 목록에 넣고, 누르면 알림 화면을 연다.
///   로그인 전에 눌렀으면 로그인이 끝난 뒤 연다.
class PushSessionBinding extends ConsumerStatefulWidget {
  const PushSessionBinding({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PushSessionBinding> createState() => _PushSessionBindingState();
}

class _PushSessionBindingState extends ConsumerState<PushSessionBinding> {
  final _subscriptions = <StreamSubscription<Object?>>[];
  StreamSubscription<String>? _tokenRefreshes;

  /// 이 로그인 세션의 등록을 시작했는지 (설정이 꺼져 있어 보내지 않았어도 true).
  var _started = false;

  /// 서버에 토큰을 보냈는지. 보낸 적이 있을 때만 해제·삭제한다.
  var _tokenSent = false;
  var _generation = 0;
  PushMessage? _pendingOpen;

  PushService get _push => ref.read(pushServiceProvider);

  bool get _signedIn {
    final session = ref.read(sessionProvider);
    return !session.isLoading &&
        !session.hasError &&
        session.value?.nextStep == NextStep.home;
  }

  bool get _signedOut {
    final session = ref.read(sessionProvider);
    return !session.isLoading && !session.hasError && session.value == null;
  }

  @override
  void initState() {
    super.initState();
    _subscriptions
      ..add(_push.foregroundMessages.listen(_receiveForeground))
      ..add(_push.openedMessages.listen(_open));
    unawaited(
      _push.initialMessage().then((message) {
        if (message != null && mounted) _open(message);
      }),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncSession();
    });
  }

  void _syncSession() {
    if (_signedIn) {
      if (!_started) unawaited(_register());
      if (_pendingOpen case final message?) {
        _pendingOpen = null;
        _open(message);
      }
    } else if (_signedOut && _started) {
      _started = false;
      unawaited(_dropToken());
    }
  }

  Future<void> _register() async {
    _started = true;
    final generation = ++_generation;
    final preferences = await ref
        .read(notificationPreferencesRepositoryProvider)
        .load();
    if (!preferences.pushEnabled || !await _push.isPermitted()) return;
    final token = await _push.token();
    if (!mounted || generation != _generation || token == null) return;
    final tokens = ref.read(pushTokenRepositoryProvider);
    // 보내는 도중 로그아웃해도 해제되도록 먼저 표시한다.
    _tokenSent = true;
    await tokens.register(token);
    if (!mounted || generation != _generation) return;
    await _tokenRefreshes?.cancel();
    _tokenRefreshes = _push.tokenRefreshes.listen((token) {
      if (generation == _generation) unawaited(tokens.register(token));
    });
  }

  /// 허용 팝업 답이나 설정 > 푸시 알림 받기가 바뀌었다. 로그인 중이면 지금 값으로 다시 맞춘다.
  Future<void> _onPreferencesChanged() async {
    if (!_signedIn) return;
    await _dropToken();
    if (mounted && _signedIn) await _register();
  }

  /// 보낸 토큰을 해제·삭제하고, 진행 중인 등록 결과는 버린다.
  Future<void> _dropToken() async {
    ++_generation;
    unawaited(_tokenRefreshes?.cancel());
    _tokenRefreshes = null;
    if (!_tokenSent) return;
    _tokenSent = false;
    await ref.read(pushTokenRepositoryProvider).unregister();
    await _push.deleteToken();
  }

  Future<void> _receiveForeground(PushMessage message) async {
    if (!_signedIn) return;
    final session = ref.read(sessionProvider).value;
    final repository = ref.read(sessionNotificationRepositoryProvider);
    final roomId = switch (message.data) {
      {'type': 'inquiry' || 'chatMessage', 'roomId': final String id}
          when id.isNotEmpty =>
        id,
      {'type': 'inquiry' || 'chatMessage', 'roomId': final int id}
          when id > 0 =>
        id.toString(),
      _ => null,
    };
    if (roomId != null && ref.read(chatAlertAccountIdProvider) != null) {
      try {
        final muted = await ref.read(chatRoomAlertsProvider.future);
        if (muted.contains(roomId)) return;
      } catch (_) {
        // 기기 설정을 읽지 못한 경우 기존 알림 수신 동작을 유지한다.
      }
      if (!mounted ||
          !_signedIn ||
          !identical(session, ref.read(sessionProvider).value) ||
          !identical(
            repository,
            ref.read(sessionNotificationRepositoryProvider),
          ) ||
          ref.read(chatAlertAccountIdProvider) == null) {
        return;
      }
    }
    await repository.receive(message, DateTime.now());
  }

  void _open(PushMessage message) {
    if (!_signedIn) {
      _pendingOpen = message;
      return;
    }
    // 사용자가 직접 누른 OS 알림은 앱이 열려 있을 때의 음소거 범위 밖이다.
    unawaited(
      ref
          .read(sessionNotificationRepositoryProvider)
          .receive(message, DateTime.now()),
    );
    ref.read(routerProvider).push(AppRoutes.notifications);
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(_tokenRefreshes?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider, (_, _) => _syncSession());
    ref.listen(
      pushPreferenceRevisionProvider,
      (_, _) => unawaited(_onPreferencesChanged()),
    );
    return widget.child;
  }
}
