import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

/// 스크롤 화면 안의 iOS 지도 하나를 맡는다. 뷰와 핀은 유지하고 엔진만 제어한다.
/// 부모가 움직이는 동안과 다른 탭·화면에 가려진 동안 렌더링을 쉰다.
/// 플러그인은 앱이 비활성일 때만 엔진을 멈추므로 가려진 지도는 여기서 멈춰야 한다.
class VenueMapPlayback with WidgetsBindingObserver, KakaoMapLifecycle {
  VenueMapPlayback({required this.onResumeFailed}) {
    WidgetsBinding.instance.addObserver(this);
    onMapPaused = () => _nativeActive = false;
    onMapResumed = _nativeResumed;
  }

  final VoidCallback onResumeFailed;
  ValueListenable<bool>? _scrolling;
  KakaoMapController? _controller;
  bool _visible = false;
  bool _nativeActive = true;
  int _nativeSession = 0;
  bool _skipFirstScroll = false;
  bool _paused = false;
  bool _busy = false;
  int? _frame;

  void bind(BuildContext context) {
    final position = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    final scrolling = position?.isScrollingNotifier;
    if (!identical(_scrolling, scrolling)) {
      _scrolling?.removeListener(_scrollChanged);
      _scrolling = scrolling;
      _scrolling?.addListener(_scrollChanged);
      _skipFirstScroll = false;
    }
    // 정보 탭은 SliverVisibility(maintainState: true)로 숨겨도 살아 있다.
    _visible =
        TickerMode.valuesOf(context).enabled &&
        ModalRoute.isCurrentOf(context) != false;
    _schedule();
  }

  void ready(KakaoMapController controller) {
    _controller = controller;
    // 핀 등록 도중 이미 시작된 스크롤에서 첫 지도를 빈 상태로 멈추지 않는다.
    _skipFirstScroll = _scrolling?.value ?? false;
  }

  void _scrollChanged() {
    if (_scrolling?.value != true) _skipFirstScroll = false;
    _schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _schedule();
  }

  void _nativeResumed() {
    // iOS 플러그인도 앱 활성화 시 직접 activateEngine을 호출한다.
    _nativeSession++;
    _nativeActive = true;
    _paused = false;
    _schedule();
  }

  bool get _shouldPause =>
      !_visible || (!_skipFirstScroll && _scrolling?.value == true);

  bool get _canSync =>
      _controller != null &&
      _nativeActive &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  void _schedule() {
    if (!_canSync || _busy || _frame != null || _paused == _shouldPause) return;
    // 같은 프레임 안에 끝난 이동이나 곧바로 이어진 드래그는 한 번에 반영한다.
    _frame = WidgetsBinding.instance.scheduleFrameCallback((_) {
      _frame = null;
      unawaited(_sync());
    });
  }

  Future<void> _sync() async {
    if (!_canSync || _busy || _paused == _shouldPause) return;
    final controller = _controller!;
    final session = _nativeSession;
    final pause = _shouldPause;
    _busy = true;
    _paused = pause;
    try {
      if (pause) {
        await controller.pause();
      } else {
        await controller.resume();
      }
    } catch (_) {
      // 정지 응답을 잃어도 이동 종료 시 재개한다. iOS가 이미 다시 켠 지도는 건드리지 않는다.
      if (pause || _controller == null || session != _nativeSession) return;
      // 재개 도중 화면이 가려졌거나 다시 움직였다면 다음 활성·정지 시점에 재개한다.
      _paused = true;
      if (_canSync && !_shouldPause) onResumeFailed();
    } finally {
      _busy = false;
      _schedule();
    }
  }

  void dispose() {
    _controller = null;
    _scrolling?.removeListener(_scrollChanged);
    if (_frame case final id?) {
      WidgetsBinding.instance.cancelFrameCallbackWithId(id);
    }
    WidgetsBinding.instance.removeObserver(this);
    onMapPaused = null;
    onMapResumed = null;
  }
}
