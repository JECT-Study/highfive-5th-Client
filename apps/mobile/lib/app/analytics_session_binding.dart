import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/models/next_step.dart';
import '../features/auth/models/session.dart';
import '../features/auth/presentation/view_models/session_view_model.dart';
import '../shared/widgets/app_dialog.dart';
import 'analytics_consent_row.dart';
import 'providers.dart';
import 'router.dart';

/// 로그인 세션과 화면 이동을 사용 분석에 잇는다.
///
/// - 로그인하면 서버 사용자 ID로 식별한다. 로그아웃·계정 전환이면 먼저 초기화해
///   다음 이벤트가 이전 계정에 붙지 않게 한다. 토큰은 넘기지 않는다.
/// - 로그인한 화면에 자리 잡으면(알림 허용 팝업 뒤) 아직 답하지 않은 계정에게 한 번 동의를 묻는다.
///   허용하기 전에는 아무것도 보내지 않는다.
/// - 화면을 옮기면 `screen_viewed`에 경로 패턴(`/recruit/:postId`)만 남긴다. 실제 ID·검색어는 남기지 않는다.
///   퍼널은 이 경로와 완료 이벤트(`concert_created` 등)로 만든다.
class AnalyticsSessionBinding extends ConsumerStatefulWidget {
  const AnalyticsSessionBinding({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AnalyticsSessionBinding> createState() =>
      _AnalyticsSessionBindingState();
}

class _AnalyticsSessionBindingState
    extends ConsumerState<AnalyticsSessionBinding> {
  late final GoRouter _router;
  String? _userId;
  int _session = 0;
  bool _synced = false;
  String? _path;

  /// 이 계정에게 물어야 하는지 확인을 시작했는지. 계정이 바뀌면 다시 확인한다.
  var _consentChecked = false;

  @override
  void initState() {
    super.initState();
    _router = ref.read(routerProvider)
      ..routerDelegate.addListener(_onRouteChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncSession();
    });
  }

  /// 저장 중인 로딩만 건너뛴다. 세션 복원·삭제 실패는 라우터와 같이 로그아웃으로 본다.
  void _syncSession() {
    final session = ref.read(sessionProvider);
    if (session.isLoading && !session.hasError) return;
    final userId = session.hasError ? null : session.value?.userId;
    if (!_synced || userId != _userId) {
      final analytics = ref.read(analyticsProvider);
      if (_userId != null || userId == null) analytics.reset();
      _synced = true;
      _session++;
      _userId = userId;
      _consentChecked = false;
      if (userId != null) analytics.identify(userId);
      ref.invalidate(analyticsConsentProvider);
    }
    _onRouteChanged();
  }

  void _onRouteChanged() {
    if (!_synced || _router.routerDelegate.currentConfiguration.isEmpty) return;
    _askConsentIfNeeded();
    final path = _router.state.fullPath;
    if (path == null || path.isEmpty || path == _path) return;
    _path = path;
    ref.read(analyticsProvider).track('screen_viewed', {'path': path});
  }

  /// 로그인한 사람의 화면(홈 등)에 자리 잡았는지. 로그인·약관·알림 허용 화면에서는 묻지 않는다.
  bool get _settledSignedIn {
    final session = ref.read(sessionProvider);
    final matches = _router.routerDelegate.currentConfiguration;
    return !session.isLoading &&
        !session.hasError &&
        session.value?.nextStep == NextStep.home &&
        matches.isNotEmpty &&
        sessionRedirect(session, matches.uri.path) == null;
  }

  void _askConsentIfNeeded() {
    final userId = _userId;
    if (_consentChecked || userId == null || !_settledSignedIn) return;
    _consentChecked = true;
    unawaited(_askConsent(userId));
  }

  Future<void> _askConsent(String userId) async {
    final session = _session;
    final analytics = ref.read(analyticsProvider);
    if (!await analytics.shouldAskConsent()) return;
    if (!mounted || session != _session || userId != _userId) return;
    final context = _router.routerDelegate.navigatorKey.currentContext;
    if (context == null || !context.mounted) return;
    final agreed = await showAppDialog(
      context,
      title: '앱 이용 기록 수집에 동의할까요?',
      message:
          '서비스를 개선하려고 화면 이동·기능 사용 기록과 화면 기록을 모아요. '
          '계좌번호·전화번호·입력한 내용은 기록하지 않아요.\n'
          '기록은 미국의 Mixpanel, Inc.로 옮겨 2년(화면 기록은 30일) 보관해요. '
          '동의하지 않아도 모든 기능을 쓸 수 있고, 설정에서 언제든 바꿀 수 있어요.',
      cancelLabel: '동의 안 함',
      confirmLabel: '동의',
    );
    // 답하는 사이 로그아웃·계정 전환했으면 이전 계정의 답은 버린다.
    if (!mounted || session != _session || userId != _userId) return;
    await analytics.setEnabled(agreed);
    if (mounted && session == _session) {
      ref.invalidate(analyticsConsentProvider);
    }
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_onRouteChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider, (_, _) => _syncSession());
    return widget.child;
  }
}
