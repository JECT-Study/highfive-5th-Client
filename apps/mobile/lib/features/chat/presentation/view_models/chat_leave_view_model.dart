import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/chat_room.dart';
import '../providers/chat_providers.dart';

final chatLeaveProvider = NotifierProvider.autoDispose
    .family<ChatLeaveViewModel, AsyncValue<void>, String>(
      ChatLeaveViewModel.new,
      dependencies: [chatRepositoryProvider],
    );

/// 방을 내 메시지함에서 숨긴다. 요청을 보내는 동안에는 같은 방에 다시 요청하지 않는다.
class ChatLeaveViewModel extends Notifier<AsyncValue<void>> {
  ChatLeaveViewModel(this.roomId);

  final String roomId;

  @override
  AsyncValue<void> build() {
    ref.watch(chatRepositoryProvider);
    return const AsyncData(null);
  }

  Future<bool> leave() async {
    if (state.isLoading) return false;
    final repository = ref.read(chatRepositoryProvider);
    state = const AsyncLoading();
    final result = await AsyncValue.guard<void>(() async {
      if (repository == null) {
        throw const ChatException(ChatFailure.unavailable);
      }
      await repository.leaveRoom(roomId);
      // 세션 폐기는 Provider 갱신보다 먼저 일어날 수 있다.
      repository.roleRevision;
    });
    if (!ref.mounted ||
        !identical(repository, ref.read(chatRepositoryProvider))) {
      return false;
    }
    state = result;
    return result.hasValue;
  }
}
