import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/push/push_service.dart';
import '../features/auth/models/next_step.dart';
import '../features/auth/presentation/view_models/session_view_model.dart';
import '../features/notifications/presentation/providers/notification_providers.dart';
import 'providers.dart';
import 'router.dart';
import 'routes.dart';

/// 로그인 세션과 푸시를 잇는다. `main.dart`의 앱에서만 켠다 (테스트는 Firebase가 없다).
///
/// - 로그인하면 푸시 토큰을 서버에 등록하고, 바뀌면 다시 등록한다.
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
  var _registered = false;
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
      ..add(_push.foregroundMessages.listen(_receive))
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
      if (!_registered) unawaited(_register());
      if (_pendingOpen case final message?) {
        _pendingOpen = null;
        _open(message);
      }
    } else if (_signedOut && _registered) {
      unawaited(_unregister());
    }
  }

  Future<void> _register() async {
    _registered = true;
    final generation = ++_generation;
    final preferences = await ref
        .read(notificationPreferencesRepositoryProvider)
        .load();
    if (!preferences.pushEnabled || !await _push.isPermitted()) return;
    final token = await _push.token();
    if (!mounted || generation != _generation || token == null) return;
    final tokens = ref.read(pushTokenRepositoryProvider);
    await tokens.register(token);
    if (!mounted || generation != _generation) return;
    await _tokenRefreshes?.cancel();
    _tokenRefreshes = _push.tokenRefreshes.listen((token) {
      if (generation == _generation) unawaited(tokens.register(token));
    });
  }

  Future<void> _unregister() async {
    _registered = false;
    ++_generation;
    unawaited(_tokenRefreshes?.cancel());
    _tokenRefreshes = null;
    await ref.read(pushTokenRepositoryProvider).unregister();
    await _push.deleteToken();
  }

  void _receive(PushMessage message) {
    if (!_signedIn) return;
    unawaited(
      ref
          .read(sessionNotificationRepositoryProvider)
          .receive(message, DateTime.now()),
    );
  }

  void _open(PushMessage message) {
    if (!_signedIn) {
      _pendingOpen = message;
      return;
    }
    _receive(message);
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
    return widget.child;
  }
}
