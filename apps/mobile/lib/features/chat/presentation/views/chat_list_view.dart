import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/app_tab_list.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../models/chat_inbox_item.dart';
import '../../models/chat_room.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_room_alerts.dart';
import '../view_models/chat_command_view_model.dart';
import '../view_models/chat_inbox_view_model.dart';
import '../view_models/chat_inbox_leave_view_model.dart';
import '../view_models/chat_leave_view_model.dart';
import '../widgets/chat_inbox_editor.dart';
import '../widgets/chat_inbox_list.dart';
import '../widgets/chat_inbox_menu.dart';
import '../widgets/chat_leave_confirmation.dart';
import '../widgets/chat_status.dart';

/// Layout: 상단 제목·탭 고정, 본문 ListView 한 곳만 스크롤한다.
class ChatListView extends ConsumerStatefulWidget {
  const ChatListView({
    super.key,
    required this.onOpenRoom,
    this.demoControls,
    this.inquiryTarget,
    this.onBack,
    this.isActive = true,
    this.requestedTab,
    this.onChangeRequestedTab,
  });

  final ValueChanged<String> onOpenRoom;
  final Widget? demoControls;

  /// fake 세션의 데모 공고. 실제 문의하기는 공고 상세에서 시작한다.
  final InquiryTarget? inquiryTarget;
  final VoidCallback? onBack;
  final bool isActive;

  /// 다른 화면에서 직접 지정한 탭. 일반 메시지함 진입 시에는 마지막 선택을 유지한다.
  final ChatInboxTab? requestedTab;
  final VoidCallback? onChangeRequestedTab;

  @override
  ConsumerState<ChatListView> createState() => _ChatListViewState();
}

class _ChatListViewState extends ConsumerState<ChatListView> {
  late ChatInboxTab _tab = widget.requestedTab ?? ChatInboxTab.all;
  String? _leaveRoomId;
  ChatInboxAction? _editing;

  Future<void> _openMenu() async {
    final repository = ref.read(chatRepositoryProvider);
    final tab = _tab;
    final route = ModalRoute.of(context);
    final action = await showChatInboxMenu(
      context,
      canEdit: repository != null,
    );
    if (!mounted ||
        !widget.isActive ||
        route?.isCurrent != true ||
        _tab != tab ||
        !identical(repository, ref.read(chatRepositoryProvider))) {
      return;
    }
    if (action != null) {
      setState(() {
        _leaveRoomId = null;
        _editing = action;
      });
    }
  }

  void _finishEdit() => setState(() => _editing = null);

  Future<void> _confirmLeave(String roomId) {
    final tab = _tab;
    setState(() => _leaveRoomId = roomId);
    return confirmChatRoomLeave(
      context,
      ref,
      roomId: roomId,
      isCurrentRoom: () => widget.isActive && _tab == tab,
      canLeave: () {
        final items = ref.read(chatInboxProvider(tab)).asData?.value;
        return items?.any((item) => item.roomId == roomId && item.canLeave) ==
            true;
      },
    );
  }

  @override
  void didUpdateWidget(ChatListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final requested = widget.requestedTab;
    if (_editing != null &&
        (!widget.isActive ||
            (requested != null && requested != oldWidget.requestedTab))) {
      _editing = null;
    }
    if (requested != null && oldWidget.requestedTab != requested) {
      _tab = requested;
      _leaveRoomId = null;
    }
    if (!oldWidget.isActive && widget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.isActive) ref.invalidate(chatRoomsProvider(_tab));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(chatRepositoryProvider, (previous, next) {
      if (!identical(previous, next)) {
        setState(() {
          _editing = null;
          _leaveRoomId = null;
        });
      }
    });
    final inbox = ref.watch(chatInboxProvider(_tab));
    final command = ref.watch(chatCommandProvider);
    final repository = ref.watch(chatRepositoryProvider);
    final leave = _leaveRoomId == null
        ? null
        : ref.watch(chatLeaveProvider(_leaveRoomId!));
    final busy =
        _editing == ChatInboxAction.edit &&
        ref.watch(chatInboxLeaveProvider(_tab));
    final muted =
        ref.watch(chatRoomAlertsProvider).asData?.value ?? const <String>{};
    return PopScope(
      canPop: _editing == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _editing != null && !busy) _finishEdit();
      },
      child: Scaffold(
        appBar: AppTopBar(
          title: '메시지',
          leading: _editing == null && widget.onBack == null
              ? null
              : AppIconButton(
                  key: const ValueKey('chat_inbox_back'),
                  icon: const AppIcon(AppIcons.arrowBack),
                  tooltip: '뒤로',
                  onPressed: busy
                      ? null
                      : (_editing != null ? _finishEdit : widget.onBack),
                ),
          trailing: _editing != null
              ? null
              : AppIconButton(
                  key: const ValueKey('chat_inbox_more'),
                  icon: const AppIcon(AppIcons.more),
                  tooltip: '메시지함 더보기',
                  onPressed: leave?.isLoading == true ? null : _openMenu,
                ),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              ?widget.demoControls,
              if (widget.inquiryTarget case final target?)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.x5),
                  child: AppButton(
                    key: const ValueKey('chat_open_inquiry'),
                    label: 'FAKE · 공연 문의 시작하기',
                    loading: command.isLoading,
                    onPressed: command.isLoading
                        ? null
                        : () async {
                            final roomId = await ref
                                .read(chatCommandProvider.notifier)
                                .createInquiry(
                                  recruitPostId: target.postId,
                                  bandId: target.applicant.id,
                                );
                            if (roomId != null && context.mounted) {
                              widget.onOpenRoom(roomId);
                            }
                          },
                  ),
                ),
              if (command.hasError) ChatStatus(error: command.error!),
              if (leave?.error case final error?) ChatStatus(error: error),
              AppTabList(
                labels: const ['전체', '받은 문의', '보낸 문의', '공연 채팅'],
                selectedIndex: _tab.index,
                style: AppTabListStyle.subtle,
                onSelected: (index) {
                  if (busy) return;
                  final selected = ChatInboxTab.values[index];
                  setState(() {
                    _tab = selected;
                    _leaveRoomId = null;
                  });
                  if (widget.requestedTab != null &&
                      selected != widget.requestedTab) {
                    widget.onChangeRequestedTab?.call();
                  }
                },
              ),
              Expanded(
                child: _editing != null
                    ? ChatInboxEditor(
                        key: ValueKey((repository, _tab)),
                        tab: _tab,
                        mode: _editing!,
                        onDone: _finishEdit,
                      )
                    : inbox.when(
                        skipLoadingOnReload: false,
                        skipLoadingOnRefresh: false,
                        loading: () => const LoadingView(),
                        error: (error, _) => Center(
                          child: ChatStatus(
                            error: error,
                            onRetry: repository == null
                                ? null
                                : () => ref.invalidate(chatRoomsProvider(_tab)),
                          ),
                        ),
                        data: (items) => ChatInboxList(
                          key: ValueKey((repository, _tab)),
                          tab: _tab,
                          items: items,
                          mutedRoomIds: muted,
                          onOpenRoom: widget.onOpenRoom,
                          onLeaveRoom: leave?.isLoading == true
                              ? null
                              : _confirmLeave,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
