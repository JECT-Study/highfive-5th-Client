import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_list_row.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../models/chat_room.dart';
import '../providers/chat_providers.dart';
import '../view_models/chat_moderation_view_model.dart';
import '../view_models/chat_room_mute_view_model.dart';
import 'chat_room_report.dart';
import 'chat_status.dart';

enum _Action { mute, unmute, report, block, leave }

/// 채팅방 더보기 (Figma 문의방 2216:138226, 공연방 2543:31165).
/// 차단하기는 서버가 차단할 상대([ChatRoom.blockTarget])를 줄 때만 보이고, 차단하면 [onBlocked]로 방을 나간다.
Future<void> showChatRoomActions(
  BuildContext context,
  WidgetRef ref, {
  required ChatRoom room,
  required bool Function() isSameRoom,
  required VoidCallback onLeave,
  VoidCallback? onBlocked,
}) async {
  final concert = room.kind == ChatRoomKind.performance;
  final route = ModalRoute.of(context);
  final repository = ref.read(chatRepositoryProvider);
  if (repository == null) return;
  bool stillHere() =>
      context.mounted &&
      route?.isCurrent == true &&
      isSameRoom() &&
      identical(repository, ref.read(chatRepositoryProvider));
  // 팝업 경로에서도 열린 방의 계정·권한·알림 설정을 그대로 구독한다.
  final container = ProviderScope.containerOf(context, listen: false);
  final action = await showAppBottomSheet<_Action>(
    context,
    scrollable: true,
    backgroundColor: context.colors.fillNormal,
    builder: (_) => UncontrolledProviderScope(
      container: container,
      child: Consumer(
        builder: (context, ref, _) {
          final sameSession = identical(
            repository,
            ref.watch(chatRepositoryProvider),
          );
          final current = sameSession
              ? ref.watch(chatRoomProvider(room.id)).asData?.value
              : null;
          void pick(_Action value) => Navigator.pop(context, value);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: concert ? 0 : AppSpacing.x2_5,
            children: [
              if (current != null) ...[
                _RoomActionRow(
                  key: const ValueKey('chat_room_menu_alerts'),
                  concert: concert,
                  title: current.muted ? '알림 켜기' : '알림 끄기',
                  leading: AppIcon(
                    current.muted ? AppIcons.bell : AppIcons.bellSlash,
                  ),
                  onTap: () =>
                      pick(current.muted ? _Action.unmute : _Action.mute),
                ),
                _RoomActionRow(
                  key: const ValueKey('chat_room_menu_report'),
                  concert: concert,
                  title: '신고하기',
                  leading: const AppIcon(AppIcons.report),
                  onTap: () => pick(_Action.report),
                ),
                if (current.blockTarget?.hasValidIdentity == true &&
                    onBlocked != null)
                  _RoomActionRow(
                    key: const ValueKey('chat_room_menu_block'),
                    concert: concert,
                    title: '차단하기',
                    leading: const AppIcon(AppIcons.prohibition),
                    onTap: () => pick(_Action.block),
                  ),
                if (current.access.canLeave)
                  _RoomActionRow(
                    key: const ValueKey('chat_room_menu_leave'),
                    concert: concert,
                    title: '채팅방 나가기',
                    leading: const AppIcon(AppIcons.trashBin),
                    destructive: true,
                    onTap: () => pick(_Action.leave),
                  ),
              ],
              if (!concert || current == null)
                AppButton(
                  key: const ValueKey('chat_room_menu_close'),
                  label: '닫기',
                  variant: AppButtonVariant.weak,
                  onRaisedSurface: true,
                  onPressed: () => Navigator.pop(context),
                ),
            ],
          );
        },
      ),
    ),
  );
  if (!context.mounted || !stillHere() || action == null) return;
  final latest = ref.read(chatRoomProvider(room.id)).asData?.value;
  if (latest == null) return;

  switch (action) {
    case _Action.mute:
    case _Action.unmute:
      final mute = action == _Action.mute;
      final changed = await ref.read(chatRoomMuteProvider.notifier).setMuted({
        room.id,
      }, mute);
      if (changed == null || !context.mounted || !stillHere()) return;
      showAppToast(
        context,
        changed.isEmpty
            ? '채팅방 알림을 바꾸지 못했어요. 다시 시도해 주세요.'
            : mute
            ? '이 채팅방 알림을 껐어요.'
            : '이 채팅방 알림을 켰어요.',
      );
    case _Action.report:
      await reportChatRoom(
        context,
        ref,
        roomId: room.id,
        isCurrentRoom: stillHere,
      );
    case _Action.block:
      final target = latest.blockTarget;
      if (target == null || !target.hasValidIdentity || onBlocked == null) {
        return;
      }
      await _block(
        context,
        ref,
        roomId: room.id,
        target: target,
        stillHere: stillHere,
        onBlocked: onBlocked,
      );
    case _Action.leave:
      if (latest.access.canLeave) onLeave();
  }
}

/// Figma 2614:35196 차단 확인 팝업. 차단에 성공하면 이 방은 메시지함에서 사라지므로 방을 나간다.
Future<void> _block(
  BuildContext context,
  WidgetRef ref, {
  required String roomId,
  required ChatBlockTarget target,
  required bool Function() stillHere,
  required VoidCallback onBlocked,
}) async {
  final confirmed = await showAppDialog(
    context,
    title: '${target.bandName}의\n${target.nickname}님을 차단할까요?',
    message: '차단하면 이 사람의 메시지를 받지 않고\n이 채팅방은 목록에서 사라져요.',
    cancelLabel: '취소',
    confirmLabel: '차단하기',
    destructive: true,
    raisedSurface: true,
  );
  if (!confirmed || !context.mounted || !stillHere()) return;
  final latest = ref.read(chatRoomProvider(roomId)).asData?.value;
  final current = latest?.blockTarget;
  if (latest?.id != roomId ||
      latest?.kind != ChatRoomKind.inquiry ||
      !target.hasValidIdentity ||
      current?.hasValidIdentity != true ||
      current?.userId != target.userId ||
      current?.bandId != target.bandId ||
      current?.bandName != target.bandName ||
      current?.nickname != target.nickname) {
    showAppToast(context, '차단 대상 정보를 확인할 수 없어요. 다시 확인해 주세요.');
    return;
  }
  final moderation = chatModerationProvider(roomId);
  final blocked = await ref.read(moderation.notifier).block();
  if (!context.mounted || !stillHere()) return;
  if (blocked) {
    showAppToast(context, '차단했어요.');
    onBlocked();
    return;
  }
  showAppToast(
    context,
    chatFailureMessage(
      ref.read(moderation).error,
      fallback: '차단하지 못했어요. 다시 시도해 주세요.',
    ),
  );
}

/// 문의방은 아이콘 행, 공연방은 Figma 2543:31165의 텍스트 행과 구분선을 쓴다.
class _RoomActionRow extends StatelessWidget {
  const _RoomActionRow({
    super.key,
    required this.title,
    required this.leading,
    required this.concert,
    required this.onTap,
    this.destructive = false,
  });

  final String title;
  final Widget leading;
  final bool concert;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    if (!concert) {
      return AppListRow(
        title: title,
        leading: leading,
        enabled: onTap != null,
        onTap: onTap,
        destructive: destructive,
      );
    }
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.lineNeutral)),
      ),
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x1),
          minimumSize: const Size(0, kMinInteractiveDimension),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: destructive
              ? colors.statusDestructive
              : colors.labelNormal,
          disabledForegroundColor: colors.labelAlternative,
          textStyle: context.textStyles.body1Regular,
        ),
        child: Text(title),
      ),
    );
  }
}
