import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/chat_inbox_item.dart';
import '../providers/chat_providers.dart';
import 'chat_inbox_view_model.dart';

final chatInboxLeaveProvider = NotifierProvider.autoDispose
    .family<ChatInboxLeaveViewModel, bool, ChatInboxTab>(
      ChatInboxLeaveViewModel.new,
      dependencies: [
        chatRepositoryProvider,
        chatInboxProvider,
        chatRoomsProvider,
      ],
    );

/// 일괄 API가 없어 확인받은 방을 하나씩 숨긴다. 실패하거나 응답이 끊긴 방은
/// 재전송하지 않고 목록을 다시 조회해 사용자가 현재 상태를 확인하게 한다.
class ChatInboxLeaveViewModel extends Notifier<bool> {
  ChatInboxLeaveViewModel(this.tab);

  final ChatInboxTab tab;

  @override
  bool build() {
    ref.watch(chatRepositoryProvider);
    return false;
  }

  Future<Set<String>?> leave(
    Set<String> selected, {
    required bool Function() isCurrentVisit,
  }) async {
    final visit = ref;
    final repository = visit.read(chatRepositoryProvider);
    if (state || selected.isEmpty || repository == null) return null;
    state = true;
    bool isCurrent() =>
        visit.mounted &&
        identical(repository, visit.read(chatRepositoryProvider));
    final completed = <String>{};
    try {
      for (final id in selected) {
        if (!isCurrent() || !isCurrentVisit()) return null;
        final inbox = visit.read(chatInboxProvider(tab));
        if (inbox.isLoading ||
            inbox.hasError ||
            inbox.asData?.value.any(
                  (row) => row.roomId == id && row.canLeave,
                ) !=
                true) {
          continue;
        }
        try {
          await repository.leaveRoom(id);
          completed.add(id);
        } on Exception {
          // 나머지 방은 독립적으로 처리한다. 이 방은 성공으로 기록하지 않는다.
        }
      }
      if (!isCurrent() || !isCurrentVisit()) return null;
      if (completed.length != selected.length) {
        visit.invalidate(chatRoomsProvider(tab));
      }
      return completed;
    } finally {
      if (isCurrent()) state = false;
    }
  }
}
