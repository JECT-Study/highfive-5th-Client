import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../providers/chat_providers.dart';
import '../view_models/chat_leave_view_model.dart';

/// 확인하는 동안 세션·방 또는 나가기 권한이 바뀌면 요청하지 않는다.
Future<void> confirmChatRoomLeave(
  BuildContext context,
  WidgetRef ref, {
  required String roomId,
  required bool Function() isCurrentRoom,
  bool Function()? canLeave,
  VoidCallback? onLeft,
}) async {
  final route = ModalRoute.of(context);
  final repository = ref.read(chatRepositoryProvider);
  bool stillHere() =>
      context.mounted &&
      route?.isCurrent == true &&
      isCurrentRoom() &&
      identical(repository, ref.read(chatRepositoryProvider));
  // 목록에서는 해당 행의 권한을 읽고, 열린 방에서는 상세의 최신 권한을 읽는다.
  final mayLeave =
      canLeave ??
      () =>
          ref.read(chatRoomProvider(roomId)).asData?.value.access.canLeave ==
          true;
  final command = chatLeaveProvider(roomId);
  if (repository == null ||
      !stillHere() ||
      !mayLeave() ||
      ref.read(command).isLoading) {
    return;
  }
  final confirmed = await showChatLeaveDialog(context);
  if (!confirmed || !stillHere() || !mayLeave()) return;
  final left = await ref.read(command.notifier).leave();
  if (left && stillHere()) onLeft?.call();
}

/// 단건·여러 방 모두 현재 서버가 보장하는 개인별 숨김 동작을 안내한다.
Future<bool> showChatLeaveDialog(BuildContext context, {int count = 1}) {
  final colors = context.colors;
  return showAppDialog(
    context,
    title: count == 1 ? '채팅방을 나갈까요?' : '채팅방 $count개를 나갈까요?',
    message: '내 메시지함에서 대화가 사라져요. 새 메시지가 오면 다시 표시돼요.',
    icon: CircleAvatar(
      radius: AppDialogTokens.alertIconRadius,
      backgroundColor: colors.fillEmphasis,
      child: AppIcon(AppIcons.exclamation, color: colors.statusDestructive),
    ),
    confirmLabel: '나가기',
    cancelLabel: '취소',
    destructive: true,
    raisedSurface: true,
  );
}
