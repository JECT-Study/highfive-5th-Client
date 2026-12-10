import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../data/repositories/chat_room_alert_store.dart';

/// 인증된 계정 ID를 앱에서 주입한다. 계정이 불명확할 때 기기 공용 값으로 저장하지 않는다.
final chatAlertAccountIdProvider = Provider<String?>(
  (ref) => null,
  dependencies: const [],
);

final chatRoomAlertStoreProvider = Provider<ChatRoomAlertStore>(
  (ref) => getIt<ChatRoomAlertStore>(),
  dependencies: const [],
);

final chatRoomAlertsProvider =
    AsyncNotifierProvider<ChatRoomAlerts, Set<String>>(
      ChatRoomAlerts.new,
      dependencies: [chatAlertAccountIdProvider, chatRoomAlertStoreProvider],
      retry: (_, _) => null,
    );

class ChatRoomAlerts extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final userId = ref.watch(chatAlertAccountIdProvider);
    if (userId == null) throw StateError('계정을 확인할 수 없어요.');
    return ref.watch(chatRoomAlertStoreProvider).read(userId);
  }

  Future<void> setMuted(Set<String> roomIds, bool muted) async {
    final session = ref;
    final userId = session.read(chatAlertAccountIdProvider);
    if (userId == null ||
        state.isLoading ||
        !state.hasValue ||
        state.hasError) {
      throw StateError('방 알림 설정을 아직 사용할 수 없어요.');
    }
    if (roomIds.isEmpty) return;
    bool isCurrent() =>
        session.mounted && session.read(chatAlertAccountIdProvider) == userId;
    final updated = await session
        .read(chatRoomAlertStoreProvider)
        .setMuted(
          userId,
          Set.unmodifiable(roomIds),
          muted,
          isCurrent: isCurrent,
        );
    if (!isCurrent()) throw StateError('로그인 계정이 바뀌었어요.');
    state = AsyncData(updated);
  }
}
