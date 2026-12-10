import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/chat_inbox_item.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_room_alerts.dart';
import '../view_models/chat_inbox_leave_view_model.dart';
import '../view_models/chat_inbox_view_model.dart';
import 'chat_inbox_list.dart';
import 'chat_inbox_menu.dart';
import 'chat_leave_confirmation.dart';
import 'chat_status.dart';

class ChatInboxEditor extends ConsumerStatefulWidget {
  const ChatInboxEditor({
    super.key,
    required this.tab,
    required this.mode,
    required this.onDone,
  });

  final ChatInboxTab tab;
  final ChatInboxAction mode;
  final VoidCallback onDone;

  @override
  ConsumerState<ChatInboxEditor> createState() => _ChatInboxEditorState();
}

class _ChatInboxEditorState extends ConsumerState<ChatInboxEditor> {
  final _selected = <String>{};
  String? _feedback;
  bool _confirming = false;

  void _toggle(String id) {
    setState(() {
      _feedback = null;
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  Future<void> _confirm(Set<String> selected) async {
    if (_confirming || selected.isEmpty) return;
    final route = ModalRoute.of(context);
    final repository = ref.read(chatRepositoryProvider);
    final command = chatInboxLeaveProvider(widget.tab);
    if (repository == null || ref.read(command)) return;
    setState(() => _confirming = true);
    try {
      final confirmed = await showChatLeaveDialog(
        context,
        count: selected.length,
      );
      if (!confirmed ||
          !mounted ||
          route?.isCurrent != true ||
          !identical(repository, ref.read(chatRepositoryProvider))) {
        return;
      }
      final completed = await ref
          .read(command.notifier)
          .leave(
            selected,
            isCurrentVisit: () => mounted && route?.isCurrent == true,
          );
      if (!mounted ||
          completed == null ||
          !identical(repository, ref.read(chatRepositoryProvider))) {
        return;
      }
      if (completed.length == selected.length) {
        widget.onDone();
      } else {
        setState(() {
          _selected.removeAll(completed);
          _feedback =
              '${selected.length}개 중 ${completed.length}개 방에서 나갔어요. '
              '나머지 방은 목록에서 상태를 확인해 주세요.';
        });
      }
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  Future<void> _changeAlerts(Set<String> selected, bool mute) async {
    if (_confirming || selected.isEmpty) return;
    final repository = ref.read(chatRepositoryProvider);
    if (repository == null) return;
    setState(() => _confirming = true);
    try {
      await ref.read(chatRoomAlertsProvider.notifier).setMuted(selected, mute);
      if (mounted && identical(repository, ref.read(chatRepositoryProvider))) {
        widget.onDone();
      }
    } catch (_) {
      if (mounted && identical(repository, ref.read(chatRepositoryProvider))) {
        setState(() => _feedback = '알림 설정을 저장하지 못했어요. 다시 시도해 주세요.');
      }
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tab = widget.tab;
    final inbox = ref.watch(chatInboxProvider(tab));
    final alerts = widget.mode == ChatInboxAction.notifications;
    final preferences = ref.watch(chatRoomAlertsProvider);
    final muted = preferences.asData?.value ?? const <String>{};
    final busy = alerts ? _confirming : ref.watch(chatInboxLeaveProvider(tab));
    final rows = inbox.isLoading || inbox.hasError ? null : inbox.asData?.value;
    final selected = {
      for (final row in rows ?? const <ChatInboxItem>[])
        if ((alerts || row.canLeave) && _selected.contains(row.roomId))
          row.roomId,
    };
    final mute = selected.isEmpty || !selected.every(muted.contains);
    final restricted = rows?.any((row) => !row.canLeave) == true;
    return Column(
      children: [
        Expanded(
          child: inbox.when(
            skipLoadingOnRefresh: false,
            skipLoadingOnReload: false,
            loading: () => const LoadingView(),
            error: (error, _) => Center(
              child: ChatStatus(
                error: error,
                onRetry: () => ref.invalidate(chatRoomsProvider(tab)),
              ),
            ),
            data: (items) => ChatInboxList.editing(
              tab: tab,
              items: items,
              selectingAlerts: alerts,
              mutedRoomIds: muted,
              selection: selected,
              onToggle: busy || _confirming || rows == null ? null : _toggle,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.x5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x3,
            children: [
              if (_feedback case final message?)
                Semantics(liveRegion: true, child: AppNotice(message: message))
              else if (alerts && preferences.hasError)
                AppNotice(
                  message: '알림 설정을 불러오지 못했어요.',
                  actionLabel: '다시 조회',
                  onAction: () => ref.invalidate(chatRoomAlertsProvider),
                )
              else if (alerts)
                const AppNotice(message: '이 기기의 앱 안에서 받는 채팅 알림을 설정해요.')
              else if (restricted)
                const AppNotice(message: '나갈 수 없는 채팅방은 선택할 수 없어요.'),
              AppButton(
                key: ValueKey(
                  alerts
                      ? 'chat_inbox_toggle_alerts'
                      : 'chat_inbox_leave_selected',
                ),
                label: alerts
                    ? '${selected.length}개 채팅 알림 ${mute ? '끄기' : '켜기'}'
                    : '${selected.length}개 채팅 나가기',
                variant: alerts
                    ? AppButtonVariant.fill
                    : AppButtonVariant.danger,
                loading: busy,
                onPressed:
                    selected.isEmpty ||
                        busy ||
                        _confirming ||
                        (alerts &&
                            (preferences.isLoading ||
                                !preferences.hasValue ||
                                preferences.hasError))
                    ? null
                    : () => alerts
                          ? _changeAlerts(selected, mute)
                          : _confirm(selected),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
