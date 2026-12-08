import 'package:flutter/material.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/message/inquiry_list_item.dart';
import '../../../../shared/widgets/message/message_swipe_row.dart';
import '../../../../shared/widgets/message/message_tag.dart';
import '../../models/chat_inbox_item.dart';

class ChatInboxList extends StatefulWidget {
  const ChatInboxList({
    super.key,
    required this.items,
    required this.onOpenRoom,
    this.mutedRoomIds = const {},
    this.onLeaveRoom,
    this.tab = ChatInboxTab.all,
  }) : selection = null,
       onToggle = null,
       selectingAlerts = false;

  const ChatInboxList.editing({
    super.key,
    required this.items,
    required this.tab,
    required this.selection,
    required this.selectingAlerts,
    required this.onToggle,
    required this.mutedRoomIds,
  }) : onOpenRoom = null,
       onLeaveRoom = null;

  final List<ChatInboxItem> items;
  final ValueChanged<String>? onOpenRoom;
  final Set<String>? selection;
  final Set<String> mutedRoomIds;
  final bool selectingAlerts;
  final ValueChanged<String>? onToggle;
  final ValueChanged<String>? onLeaveRoom;
  final ChatInboxTab tab;

  @override
  State<ChatInboxList> createState() => _ChatInboxListState();
}

class _ChatInboxListState extends State<ChatInboxList> {
  String? _revealedRoomId;

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return Center(
        key: const ValueKey('chat_inbox_empty'),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.x5),
          child: Text(
            switch (widget.tab) {
              ChatInboxTab.all => '아직 대화가 없어요.\n팀의 문의와 공연 채팅이 여기에 표시돼요.',
              ChatInboxTab.sent => '아직 보낸 문의가 없어요.\n팀에서 보낸 문의가 여기에 표시돼요.',
              ChatInboxTab.received =>
                '아직 받은 문의가 없어요.\n공고나 밴드 프로필로 받은 문의가 여기에 표시돼요.',
              ChatInboxTab.concert => '아직 공연 채팅이 없어요.\n참여 중인 공연의 채팅이 여기에 표시돼요.',
            },
            textAlign: TextAlign.center,
            style: context.textStyles.body1Regular.copyWith(
              color: context.colors.labelAlternative,
            ),
          ),
        ),
      );
    }
    return ListView.builder(
      key: const PageStorageKey('chat_inbox_list'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
      itemCount: widget.items.length,
      itemBuilder: (context, index) {
        final item = widget.items[index];
        final local = item.updatedAt?.toLocal();
        final hour = local == null
            ? null
            : local.hour % 12 == 0
            ? 12
            : local.hour % 12;
        final minute = local?.minute.toString().padLeft(2, '0');
        final selection = widget.selection;
        final toggle = widget.selectingAlerts || item.canLeave
            ? widget.onToggle
            : null;
        final open = widget.onOpenRoom;
        final row = InquiryListItem(
          key: ValueKey('chat_inbox_room_${item.roomId}'),
          name: item.name,
          subtitle: item.subtitle.isEmpty ? null : item.subtitle,
          message: item.message,
          muted: widget.mutedRoomIds.contains(item.roomId),
          time: local == null
              ? ''
              : '${local.hour < 12 ? '오전' : '오후'} $hour:$minute',
          unreadCount: item.unreadCount ?? 0,
          tag: switch (item.tab) {
            ChatInboxTab.received => MessageTag(
              direction: InquiryDirection.received,
              statusLabel: item.statusLabel,
            ),
            ChatInboxTab.sent => MessageTag(
              direction: InquiryDirection.sent,
              statusLabel: item.statusLabel,
            ),
            ChatInboxTab.concert || ChatInboxTab.all => null,
          },
          showCheckbox: selection != null,
          checked: selection?.contains(item.roomId) ?? false,
          onCheckedChanged: toggle == null ? null : (_) => toggle(item.roomId),
          onTap: selection != null
              ? (toggle == null ? null : () => toggle(item.roomId))
              : (open == null ? null : () => open(item.roomId)),
        );
        final onLeave = widget.onLeaveRoom;
        if (selection != null || !item.canLeave || onLeave == null) return row;
        return MessageSwipeRow(
          key: ValueKey('chat_inbox_swipe_${item.roomId}'),
          actionLabel: '나가기',
          revealed: _revealedRoomId == item.roomId,
          onRevealedChanged: (open) =>
              setState(() => _revealedRoomId = open ? item.roomId : null),
          onAction: () {
            setState(() => _revealedRoomId = null);
            onLeave(item.roomId);
          },
          child: row,
        );
      },
    );
  }
}
