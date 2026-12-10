import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/chat_providers.dart';

final chatRoomMuteProvider =
    NotifierProvider.autoDispose<ChatRoomMuteViewModel, bool>(
      ChatRoomMuteViewModel.new,
      dependencies: [chatRepositoryProvider],
    );

/// 방 알림 끄기·켜기. 상태는 바꾸는 중인지다.
/// 일괄 API가 없어 고른 방을 하나씩 바꾸고, 실패한 방은 다시 보내지 않는다.
/// 바꾸는 동안 Provider가 사라지지 않게 방 화면과 메시지함 편집이 구독한다.
class ChatRoomMuteViewModel extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(chatRepositoryProvider);
    return false;
  }

  /// 바꾼 방 ID. 이미 바꾸는 중이거나 로그인 세션이 바뀌면 null.
  Future<Set<String>?> setMuted(Set<String> roomIds, bool muted) async {
    final repository = ref.read(chatRepositoryProvider);
    if (state || roomIds.isEmpty || repository == null) return null;
    state = true;
    bool isCurrent() =>
        ref.mounted && identical(repository, ref.read(chatRepositoryProvider));
    final changed = <String>{};
    try {
      for (final id in roomIds) {
        if (!isCurrent()) return null;
        try {
          await repository.setMuted(id, muted);
          changed.add(id);
        } on Exception {
          // 나머지 방은 독립적으로 바꾼다. 이 방은 바꾼 것으로 기록하지 않는다.
        }
      }
      return isCurrent() ? changed : null;
    } finally {
      if (isCurrent()) state = false;
    }
  }
}
