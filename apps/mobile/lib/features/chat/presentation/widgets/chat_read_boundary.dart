import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/chat_room.dart';
import '../providers/chat_providers.dart';
import '../view_models/chat_inbox_view_model.dart';

/// 현재 화면·하단 탭·앱이 모두 보일 때 그린 스냅샷만 읽음 처리한다.
class ChatReadBoundary extends ConsumerStatefulWidget {
  const ChatReadBoundary({
    super.key,
    required this.roomId,
    required this.child,
    this.enabled = true,
    this.throughMessageId,
    this.observedRows,
  });

  final String roomId;
  final Widget child;
  final bool enabled;

  /// 화면에 보인 가장 최신 메시지. null이면 마지막 메시지까지 읽는다.
  final String? throughMessageId;

  /// 문의 목록의 실제 표시 행. 지정하면 마지막 메시지로 대체하지 않는다.
  /// 이 경계의 child는 목록 viewport와 같은 영역을 차지해야 한다.
  final Map<String, GlobalKey>? observedRows;

  @override
  ConsumerState<ChatReadBoundary> createState() => _ChatReadBoundaryState();
}

class _ChatReadBoundaryState extends ConsumerState<ChatReadBoundary>
    with WidgetsBindingObserver {
  bool _scheduled = false;
  ChatReadViewModel? _readModel;
  ChatRoom? _room;
  Animation<double>? _routeAnimation;
  Animation<double>? _secondaryAnimation;
  final _reported = <String>{};
  final _coverage =
      <String, ({Size size, List<({double start, double end})> spans})>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _routeAnimation?.removeStatusListener(_routeSettled);
    _secondaryAnimation?.removeStatusListener(_routeSettled);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (!identical(_routeAnimation, route?.animation)) {
      _routeAnimation?.removeStatusListener(_routeSettled);
      _routeAnimation = route?.animation;
      _routeAnimation?.addStatusListener(_routeSettled);
    }
    if (!identical(_secondaryAnimation, route?.secondaryAnimation)) {
      _secondaryAnimation?.removeStatusListener(_routeSettled);
      _secondaryAnimation = route?.secondaryAnimation;
      _secondaryAnimation?.addStatusListener(_routeSettled);
    }
  }

  void _routeSettled(AnimationStatus status) {
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      _scheduleObservation();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _scheduleObservation();
  }

  bool get _visible =>
      widget.enabled &&
      (ModalRoute.of(context)?.isCurrent ?? false) &&
      TickerMode.valuesOf(context).enabled &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  void _scheduleObservation() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted || !_visible) return;
      final room = _room;
      final viewModel = _readModel;
      final current = ref.read(chatRoomProvider(widget.roomId));
      if (room == null ||
          viewModel == null ||
          room.id != widget.roomId ||
          current.isLoading ||
          current.hasError ||
          !identical(room, current.value) ||
          !identical(viewModel, ref.read(chatReadViewModelProvider))) {
        return;
      }
      final rows = widget.observedRows;
      if (rows == null) {
        if (room.unreadCount > 0) {
          viewModel.markVisible(
            room,
            throughMessageId: widget.throughMessageId,
          );
        }
        return;
      }
      final viewport = context.findRenderObject();
      if (viewport is! RenderBox || !viewport.hasSize) return;
      var clip = viewport.localToGlobal(Offset.zero) & viewport.size;
      // 키보드/화면 경계 밖의 면적은 관찰로 세지 않는다.
      clip = clip.intersect(Offset.zero & MediaQuery.sizeOf(context));
      for (final entry in rows.entries) {
        if (_reported.contains(entry.key)) continue;
        final row = entry.value.currentContext?.findRenderObject();
        if (row is! RenderBox || !row.attached || !row.hasSize) continue;
        final bounds = row.localToGlobal(Offset.zero) & row.size;
        if (bounds.isEmpty || !bounds.overlaps(clip)) continue;
        final visible = bounds.intersect(clip);
        if (visible.width < bounds.width) continue;
        var complete = visible.height >= bounds.height;
        if (!complete && bounds.height > clip.height) {
          // 화면보다 긴 행은 여러 번에 걸쳐 모든 구간을 보여야 한다.
          // 점프해서 건너뛴 구간을 양 끝만 보고 읽었다고 처리하지 않는다.
          var coverage = _coverage[entry.key];
          if (coverage == null || coverage.size != row.size) {
            coverage = (size: row.size, spans: []);
            _coverage[entry.key] = coverage;
          }
          coverage.spans.add((
            start: visible.top - bounds.top,
            end: visible.bottom - bounds.top,
          ));
          coverage.spans.sort((a, b) => a.start.compareTo(b.start));
          final merged = <({double start, double end})>[];
          for (final span in coverage.spans) {
            if (merged.isEmpty || span.start > merged.last.end) {
              merged.add(span);
            } else if (span.end > merged.last.end) {
              merged[merged.length - 1] = (
                start: merged.last.start,
                end: span.end,
              );
            }
          }
          coverage.spans
            ..clear()
            ..addAll(merged);
          complete =
              merged.length == 1 &&
              merged.single.start <= 0 &&
              merged.single.end >= bounds.height;
        }
        if (complete) {
          _reported.add(entry.key);
          _coverage.remove(entry.key);
          viewModel.markVisible(room, throughMessageId: entry.key);
        }
      }
    });
    // lifecycle 복귀처럼 build 없이 요청되는 경우도 다음 프레임을 보장한다.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = ref.watch(chatReadViewModelProvider);
    final snapshot = ref.watch(chatRoomProvider(widget.roomId));
    if (!identical(viewModel, _readModel) || _room?.id != widget.roomId) {
      _reported.clear();
      _coverage.clear();
    }
    _readModel = viewModel;
    _room = snapshot.isLoading || snapshot.hasError ? null : snapshot.value;
    // Provider가 스냅샷을 바꾸더라도 이 boundary만 갱신한다.
    if (_visible) _scheduleObservation();
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _scheduleObservation();
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (_) {
          _scheduleObservation();
          return false;
        },
        child: widget.child,
      ),
    );
  }
}
