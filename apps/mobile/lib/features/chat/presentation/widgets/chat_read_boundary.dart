import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  });

  final String roomId;
  final Widget child;
  final bool enabled;

  /// 화면에 보인 가장 최신 메시지. null이면 마지막 메시지까지 읽는다.
  final String? throughMessageId;

  @override
  ConsumerState<ChatReadBoundary> createState() => _ChatReadBoundaryState();
}

class _ChatReadBoundaryState extends ConsumerState<ChatReadBoundary>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(() {});
  }

  bool get _visible =>
      widget.enabled &&
      (ModalRoute.of(context)?.isCurrent ?? false) &&
      TickerMode.valuesOf(context).enabled &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(chatRepositoryProvider);
    final viewModel = ref.watch(chatReadViewModelProvider);
    final snapshot = ref.watch(chatRoomProvider(widget.roomId));
    if (repository != null &&
        !snapshot.isLoading &&
        !snapshot.hasError &&
        snapshot.value != null &&
        snapshot.value!.unreadCount > 0 &&
        _visible) {
      final room = snapshot.value!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_visible || room.id != widget.roomId) return;
        if (!identical(repository, ref.read(chatRepositoryProvider))) return;
        viewModel.markVisible(room, throughMessageId: widget.throughMessageId);
      });
    }
    return widget.child;
  }
}
