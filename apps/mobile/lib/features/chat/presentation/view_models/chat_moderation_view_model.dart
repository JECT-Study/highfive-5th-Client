import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/chat_repository.dart';
import '../../models/chat_report_reason.dart';
import '../../models/chat_room.dart';
import '../providers/chat_providers.dart';

final chatModerationProvider = NotifierProvider.autoDispose
    .family<ChatModerationViewModel, AsyncValue<void>, String>(
      ChatModerationViewModel.new,
      dependencies: [chatRepositoryProvider],
    );

/// 방 신고·차단. 요청을 보내는 동안에는 같은 방에 다시 보내지 않는다.
/// 방 화면이 구독해 요청 중에 Provider가 사라지지 않게 한다.
class ChatModerationViewModel extends Notifier<AsyncValue<void>> {
  ChatModerationViewModel(this.roomId);

  final String roomId;

  @override
  AsyncValue<void> build() {
    ref.watch(chatRepositoryProvider);
    return const AsyncData(null);
  }

  Future<bool> report(ChatReportReason reason, {String? detail}) =>
      _run((repository) => repository.report(roomId, reason, detail: detail));

  Future<bool> block() => _run((repository) => repository.block(roomId));

  Future<bool> _run(
    Future<void> Function(ChatRepository repository) command,
  ) async {
    if (state.isLoading) return false;
    final repository = ref.read(chatRepositoryProvider);
    state = const AsyncLoading();
    final result = await AsyncValue.guard<void>(() async {
      if (repository == null) {
        throw const ChatException(ChatFailure.unavailable);
      }
      await command(repository);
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
