import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/band_inquiry_repository.dart';
import '../../models/chat_room.dart';
import '../providers/chat_providers.dart';

/// 방별로 더 오래된 메시지를 불러온다. 보내기와 따로 두어 불러오는 동안에도 입력을 막지 않는다.
final chatHistoryProvider = NotifierProvider.autoDispose
    .family<ChatHistoryViewModel, AsyncValue<void>, String>(
      ChatHistoryViewModel.new,
      dependencies: [chatRepositoryProvider],
    );

class ChatHistoryViewModel extends Notifier<AsyncValue<void>> {
  ChatHistoryViewModel(this.roomId);
  final String roomId;

  @override
  AsyncValue<void> build() {
    ref.watch(chatRepositoryProvider);
    return const AsyncData(null);
  }

  /// 불러오는 중이면 다시 부르지 않는다. 결과는 방 스트림으로 받는다.
  Future<void> loadOlder() async {
    if (state.isLoading) return;
    final repository = ref.read(chatRepositoryProvider);
    if (repository == null) return;
    state = const AsyncLoading();
    try {
      await repository.loadOlder(roomId);
      if (ref.mounted &&
          identical(repository, ref.read(chatRepositoryProvider))) {
        state = const AsyncData(null);
      }
    } catch (error, stack) {
      if (ref.mounted &&
          identical(repository, ref.read(chatRepositoryProvider))) {
        state = AsyncError(error, stack);
      }
    }
  }
}

final chatCommandProvider =
    NotifierProvider.autoDispose<ChatCommandViewModel, AsyncValue<void>>(
      ChatCommandViewModel.new,
      dependencies: [chatRepositoryProvider],
    );

class ChatCommandViewModel extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() {
    ref.watch(chatRepositoryProvider);
    return const AsyncData(null);
  }

  Future<T?> _run<T>(Future<T> Function() command) async {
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
      final result = await command();
      if (!ref.mounted ||
          !identical(repository, ref.read(chatRepositoryProvider))) {
        return null;
      }
      // 자식 scope 갱신 전에도 backing handle 폐기는 동기적으로 적용된다.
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

  /// 문의한 방의 id. 새 방이든 기존 방이든 같은 방으로 이동하면 된다.
  Future<String?> createInquiry({
    required String recruitPostId,
    required String bandId,
  }) => _run(
    () => ref
        .read(chatRepositoryProvider)!
        .createInquiry(recruitPostId: recruitPostId, bandId: bandId),
  );

  /// 밴드 프로필 문의도 공고 문의와 같은 중복 실행·세션 종료 처리를 따른다.
  Future<String?> createBandInquiry({
    required int targetBandId,
    required int bandId,
    bool requireSingleLeader = false,
    bool Function()? canSubmit,
  }) => _run<String?>(() {
    final repository = ref.read(chatRepositoryProvider);
    if (repository case BandInquiryRepository bands) {
      return bands.createBandInquiry(
        targetBandId: targetBandId,
        bandId: bandId,
        requireSingleLeader: requireSingleLeader,
        canSubmit: canSubmit,
      );
    }
    throw const ChatException(ChatFailure.unavailable);
  });

  Future<bool> send(
    String roomId,
    String text, {
    int? expectedRevision,
    String? bandId,
  }) async =>
      await _run(() async {
        final repository = ref.read(chatRepositoryProvider)!;
        if (expectedRevision != null &&
            repository.roleRevision != expectedRevision) {
          throw const ChatException(ChatFailure.forbidden);
        }
        await repository.send(roomId, text, bandId: bandId);
        return true;
      }) ??
      false;
}
