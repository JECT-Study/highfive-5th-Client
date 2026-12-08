import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/app_dialog.dart';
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
  final confirmed = await showAppDialog(
    context,
    title: '채팅방에서 나갈까요?',
    message: '내 메시지함에서 이 대화를 숨겨요. 새 메시지가 오면 다시 표시돼요.',
    confirmLabel: '나가기',
    cancelLabel: '취소',
  );
  if (!confirmed || !stillHere() || !mayLeave()) return;
  final left = await ref.read(command.notifier).leave();
  if (left && stillHere()) onLeft?.call();
}
