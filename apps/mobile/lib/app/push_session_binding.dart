import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/push/push_service.dart';
import '../features/auth/models/next_step.dart';
import '../features/auth/presentation/view_models/session_view_model.dart';
import '../features/notifications/data/dto/notification_push_dto.dart';
import '../features/notifications/presentation/providers/notification_providers.dart';
import '../shared/widgets/app_toast.dart';
import 'chat_composition.dart';
import 'providers.dart';
import 'router.dart';
import 'routes.dart';

/// 로그인 세션과 푸시를 잇는다. `main.dart`의 앱에서만 켠다 (테스트는 Firebase가 없다).
///
/// - 로그인하면 OS 알림 권한이 있을 때 FCM 토큰을 서버에 등록하고(`PUT /device-tokens`), 바뀌면 다시 등록한다.
///   권한이 없으면 서버 토큰을 지운다(`DELETE /device-tokens`).
/// - 허용 팝업에 답하거나 설정에서 권한을 켰을 때, 앱으로 돌아왔는데 OS 권한이 바뀌었을 때 다시 맞춘다.
/// - 로그아웃·탈퇴하면 서버가 토큰을 지운다. 앱은 진행 중인 등록 결과를 버리고 기기 토큰도 버려,
///   늦게 끝난 등록이 있어도 이전 계정의 푸시가 이 기기로 오지 않게 한다.
/// - 앱을 켜 둔 동안 현재 채팅방의 새 메시지를 제외한 푸시 제목을 안내한다. 알림 목록과 안 읽은 수는 계속 갱신한다.
/// - 푸시를 누르면 그 알림을 읽음으로 바꾸고 대상 화면(없으면 알림 화면)을 연다. 로그인 전에 눌렀으면 로그인이 끝난 뒤 연다.
///   꺼진 앱을 푸시로 열었으면 홈 같은 첫 화면이 자리 잡은 뒤 그 위에 쌓아, 뒤로 가기가 앱을 닫지 않게 한다.
class PushSessionBinding extends ConsumerStatefulWidget {
  const PushSessionBinding({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PushSessionBinding> createState() => _PushSessionBindingState();
}

class _PushSessionBindingState extends ConsumerState<PushSessionBinding>
    with WidgetsBindingObserver {
  final _subscriptions = <StreamSubscription<Object?>>[];
  StreamSubscription<String>? _tokenRefreshes;

  /// 이 로그인 세션의 토큰 맞추기를 시작했는지 (권한이 없어 보내지 않았어도 true).
  var _started = false;

  /// 서버에 토큰을 보냈는지. 보낸 적이 있을 때만 로그아웃할 때 기기 토큰을 버린다.
  var _tokenSent = false;

  /// 이 로그인 세션에서 마지막으로 서버에 맞춘 OS 알림 권한.
  bool? _permitted;
  var _generation = 0;
  PushMessage? _pendingOpen;
  ({int roomId, AppToastController toast})? _visibleChatToast;
  late final GoRouter _router;

  PushService get _push => ref.read(pushServiceProvider);

  bool get _signedIn {
    final session = ref.read(sessionProvider);
    return !session.isLoading &&
        !session.hasError &&
        session.value?.nextStep == NextStep.home;
  }

  /// 라우터가 로그인한 사람의 화면(홈 등)에 자리 잡았는지.
  /// 꺼진 앱을 푸시로 열면 첫 화면을 만들기 전이나 스플래시·로그인 화면에서 푸시를 받는다.
  /// 그때 쌓으면 대상 화면만 남아 뒤로 가기가 앱을 닫는다.
  bool get _routerSettled {
    final matches = _router.routerDelegate.currentConfiguration;
    return matches.isNotEmpty &&
        sessionRedirect(ref.read(sessionProvider), matches.uri.path) == null;
  }

  bool get _signedOut {
    final session = ref.read(sessionProvider);
    return !session.isLoading && !session.hasError && session.value == null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _router = ref.read(routerProvider)
      ..routerDelegate.addListener(_onRouteChanged);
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
      if (!_started) {
        _started = true;
        unawaited(_syncToken());
      }
      _openPending();
    } else if (_signedOut && _started) {
      _started = false;
      _dismissChatToastIfNeeded();
      unawaited(_forgetToken());
    }
  }

  /// 지금 OS 권한에 맞춰 서버 토큰을 등록하거나 지운다. 같은 값을 다시 보내도 결과가 같다.
  Future<void> _syncToken() async {
    final generation = ++_generation;
    unawaited(_tokenRefreshes?.cancel());
    _tokenRefreshes = null;
    final permitted = await _push.isPermitted();
    if (!mounted || generation != _generation) return;
    _permitted = permitted;
    final tokens = ref.read(pushTokenRepositoryProvider);
    if (!permitted) {
      await _send(tokens.unregister);
      return;
    }
    final token = await _currentToken();
    if (!mounted || generation != _generation || token == null) return;
    // 보내는 도중 로그아웃해도 기기 토큰을 버리도록 먼저 표시한다.
    _tokenSent = true;
    await _send(() => tokens.register(token));
    if (!mounted || generation != _generation) return;
    _tokenRefreshes = _push.tokenRefreshes.listen((token) {
      if (generation == _generation) {
        unawaited(_send(() => tokens.register(token)));
      }
    });
  }

  /// 기기 FCM 토큰. 받지 못하면 null (iOS가 아직 APNs 토큰을 받지 못한 경우 등).
  /// 다음에 앱을 열거나 토큰이 바뀌면 다시 보낸다.
  Future<String?> _currentToken() async {
    try {
      return await _push.token();
    } catch (error) {
      if (kDebugMode) debugPrint('[PushSession] 토큰을 받지 못함: $error');
      return null;
    }
  }

  /// 허용 팝업 답이나 설정 > 푸시 알림 받기로 OS 권한이 바뀌었을 수 있다. 로그인 중이면 다시 맞춘다.
  Future<void> _onPreferencesChanged() async {
    if (_signedIn && _started) await _syncToken();
  }

  /// 앱으로 돌아왔다. 그동안 온 알림을 다시 읽고, OS 설정에서 권한을 바꿨으면 서버 토큰을 맞춘다.
  Future<void> _onResumed() async {
    if (!_signedIn || !_started) return;
    ref.read(notificationRevisionProvider.notifier).bump();
    ref.read(refreshOpenChatsProvider)();
    final generation = _generation;
    final permitted = await _push.isPermitted();
    if (!mounted || !_signedIn || generation != _generation) return;
    if (permitted != _permitted) await _syncToken();
  }

  /// 로그아웃했다. 서버는 로그아웃·탈퇴할 때 토큰을 지운다 (세션이 없어 앱은 지울 수도 없다).
  /// 진행 중인 등록 결과는 버리고, 보낸 토큰은 기기에서도 버린다.
  Future<void> _forgetToken() async {
    ++_generation;
    _permitted = null;
    unawaited(_tokenRefreshes?.cancel());
    _tokenRefreshes = null;
    if (!_tokenSent) return;
    _tokenSent = false;
    try {
      await _push.deleteToken();
    } catch (error) {
      if (kDebugMode) debugPrint('[PushSession] 기기 토큰 삭제 실패: $error');
    }
  }

  /// 토큰 요청은 실패해도 화면을 막지 않는다. 다음에 앱을 열거나 토큰이 바뀌면 다시 보낸다.
  /// 탈퇴했거나 없는 회원(`AUTH_004`)이면 저장소가 로그아웃시킨다. 토큰 값은 로그에 남기지 않는다.
  static Future<void> _send(Future<void> Function() request) async {
    try {
      await request();
    } catch (error) {
      if (kDebugMode) debugPrint('[PushSession] 토큰 요청 실패: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_onResumed());
  }

  /// 채팅을 보고 있을 때도 알림과 대화는 갱신한다. 같은 방의 새 메시지 제목만 생략한다.
  void _receiveForeground(PushMessage message) {
    if (!_signedIn) return;
    ref.read(notificationRevisionProvider.notifier).bump();
    final push = NotificationPushDto.fromData(message.data);
    _refreshChatTarget(push.chatRoomId);
    final roomId = push.isChatMessage ? push.chatRoomId : null;
    if (roomId != null && roomId == _openRoomId) return;
    final text = switch ((message.title, message.body)) {
      (final title?, _) when title.isNotEmpty => title,
      (_, final body?) when body.isNotEmpty => body,
      _ => null,
    };
    final context = _router.routerDelegate.navigatorKey.currentContext;
    if (text != null && context != null && context.mounted) {
      showAppToast(
        context,
        text,
        onVisible: roomId == null
            ? null
            : (toast) => _trackChatToast(roomId, toast),
      );
    }
  }

  void _refreshChatTarget(int? roomId) {
    if (roomId != null) ref.read(refreshOpenChatsProvider)(roomId: roomId);
  }

  int? get _openRoomId {
    if (_router.routerDelegate.currentConfiguration.isEmpty) return null;
    final state = _router.state;
    if (state.fullPath != AppRoutes.chatRoom &&
        state.fullPath != AppRoutes.chatMembers) {
      return null;
    }
    return int.tryParse(state.pathParameters['roomId'] ?? '');
  }

  // ScaffoldMessenger의 안내는 화면을 넘어서도 남는다. 대기 중인 다른 안내를 닫지 않도록
  // 실제 표시된 채팅 안내만 추적하고, 방을 연 뒤 늦게 표시된 경우도 바로 닫는다.
  void _trackChatToast(int roomId, AppToastController toast) {
    if (!mounted || identical(_visibleChatToast?.toast, toast)) return;
    _visibleChatToast = (roomId: roomId, toast: toast);
    unawaited(
      toast.closed.then((_) {
        if (identical(_visibleChatToast?.toast, toast)) {
          _visibleChatToast = null;
        }
      }),
    );
    _dismissChatToastIfNeeded();
  }

  void _dismissChatToastIfNeeded() {
    final current = _visibleChatToast;
    if (current == null || (_signedIn && current.roomId != _openRoomId)) return;
    _visibleChatToast = null;
    current.toast.close();
  }

  /// 화면이 바뀌었다. 기다리던 푸시가 있으면 이번 이동이 끝난 다음 프레임에 연다.
  void _onRouteChanged() {
    _dismissChatToastIfNeeded();
    if (_pendingOpen == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openPending();
    });
  }

  void _openPending() {
    if (_pendingOpen case final message?) {
      _pendingOpen = null;
      _open(message);
    }
  }

  /// 푸시를 눌렀다 (BE 가이드 3-3). 그 알림을 읽음으로 바꾸고 대상 화면을 연다.
  /// 대상이 없거나 열 화면이 없으면 알림 화면을 연다.
  /// 로그인 전이거나 첫 화면이 자리 잡기 전이면 기다렸다가 연다.
  void _open(PushMessage message) {
    if (!_signedIn || !_routerSettled) {
      _pendingOpen = message;
      return;
    }
    final push = NotificationPushDto.fromData(message.data);
    ref.read(notificationRevisionProvider.notifier).bump();
    _refreshChatTarget(push.chatRoomId);
    if (push.notificationId case final id?) unawaited(_markRead(id));
    final path = switch (push.target) {
      final target? => notificationTargetPath(target),
      null => null,
    };
    _router.push(path ?? AppRoutes.notifications);
  }

  /// 읽음 처리가 실패해도 화면 이동은 막지 않는다. 알림 화면에서 다시 누를 수 있다.
  Future<void> _markRead(int notificationId) async {
    try {
      await ref
          .read(sessionNotificationRepositoryProvider)
          .markRead(notificationId);
    } catch (error) {
      if (kDebugMode) debugPrint('[PushSession] 푸시 읽음 실패: $error');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.routerDelegate.removeListener(_onRouteChanged);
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
