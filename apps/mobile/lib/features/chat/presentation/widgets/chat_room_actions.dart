import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_list_row.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../models/chat_room.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_room_alerts.dart';
import 'chat_room_report.dart';

enum _Action { mute, unmute, report, leave }

Future<void> showChatRoomActions(
  BuildContext context,
  WidgetRef ref, {
  required ChatRoom room,
  required bool Function() isSameRoom,
  required VoidCallback onLeave,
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
          final alerts = ref.watch(chatRoomAlertsProvider);
          final muted = alerts.isLoading || alerts.hasError
              ? null
              : alerts.asData?.value.contains(room.id);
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
                  title: alerts.hasError
                      ? '알림 설정 다시 불러오기'
                      : muted == true
                      ? '앱 안 알림 켜기'
                      : '앱 안 알림 끄기',
                  leading: AppIcon(
                    muted == true ? AppIcons.bell : AppIcons.bellSlash,
                  ),
                  onTap: alerts.hasError
                      ? () => ref.invalidate(chatRoomAlertsProvider)
                      : muted == null
                      ? null
                      : () => pick(muted ? _Action.unmute : _Action.mute),
                ),
                _RoomActionRow(
                  key: const ValueKey('chat_room_menu_report'),
                  concert: concert,
                  title: '메일로 신고하기',
                  leading: const AppIcon(AppIcons.report),
                  onTap: () => pick(_Action.report),
                ),
                if (current.kind == ChatRoomKind.inquiry)
                  const AppListRow(
                    key: ValueKey('chat_room_menu_block'),
                    title: '차단하기 (이용 불가)',
                    leading: AppIcon(AppIcons.prohibition),
                    enabled: false,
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
      try {
        await ref.read(chatRoomAlertsProvider.notifier).setMuted({
          room.id,
        }, mute);
        if (context.mounted && stillHere()) {
          showAppToast(
            context,
            mute ? '이 기기의 앱 안에서 이 채팅방 알림을 껐어요.' : '이 기기의 앱 안에서 이 채팅방 알림을 켰어요.',
          );
        }
      } catch (_) {
        if (context.mounted && stillHere()) {
          showAppToast(context, '채팅방 알림을 변경하지 못했어요. 다시 시도해 주세요.');
        }
      }
    case _Action.report:
      await composeChatReport(context, room: latest, isCurrentRoom: stillHere);
    case _Action.leave:
      if (latest.access.canLeave) onLeave();
  }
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
