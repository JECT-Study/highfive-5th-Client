import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/chat_repository.dart';
import '../../models/chat_room.dart';
import '../../models/inquiry_decision.dart';
import '../providers/chat_providers.dart';

/// 결정 상태는 방별로 보유한다. 방 A의 늦은 결과로 방 B를 갱신하지 않는다.
final inquiryDecisionProvider = NotifierProvider.autoDispose
    .family<InquiryDecisionViewModel, AsyncValue<void>, String>(
      InquiryDecisionViewModel.new,
      dependencies: [chatRepositoryProvider],
    );

class InquiryDecisionViewModel extends Notifier<AsyncValue<void>> {
  InquiryDecisionViewModel(this.roomId);
  final String roomId;

  @override
  AsyncValue<void> build() {
    ref.watch(chatRepositoryProvider);
    return const AsyncData(null);
  }

  Future<T?> _run<T>(
    Future<T> Function(ChatRepository repository) command,
  ) async {
    if (state.isLoading) return null;
    final repository = ref.read(chatRepositoryProvider);
    if (repository == null) {
      state = const AsyncError(
        ChatException(ChatFailure.unavailable),
        StackTrace.empty,
      );
      return null;
    }
    state = const AsyncLoading();
    try {
      // 폐기된 핸들이면 roleRevision이 sessionEnded를 던진다.
      repository.roleRevision;
      final result = await command(repository);
      if (!ref.mounted ||
          !identical(repository, ref.read(chatRepositoryProvider))) {
        return null;
      }
      // override 재빌드보다 먼저 핸들이 폐기될 수 있다. 동일 인스턴스도 재검증한다.
      repository.roleRevision;
      state = const AsyncData(null);
      return result;
    } catch (error, stack) {
      if (ref.mounted &&
          identical(repository, ref.read(chatRepositoryProvider))) {
        state = AsyncError(error, stack);
      }
      return null;
    }
  }

  Future<ChatRoom?> decide(InquiryDecision decision, {int? expectedRevision}) =>
      _run((repository) {
        if (expectedRevision != null &&
            repository.roleRevision != expectedRevision) {
          throw const ChatException(ChatFailure.forbidden);
        }
        return repository.decideInquiry(roomId, decision);
      });

  Future<ConcertMembershipGrant?> membershipGrant() =>
      _run<ConcertMembershipGrant?>(
        (repository) => repository.membershipGrant(roomId),
      );
}
