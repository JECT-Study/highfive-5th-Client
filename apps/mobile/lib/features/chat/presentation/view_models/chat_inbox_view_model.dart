import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/chat_repository.dart';
import '../../models/chat_inbox_item.dart';
import '../../models/chat_room.dart';
import '../../models/inquiry_decision.dart';
import '../providers/chat_providers.dart';

/// 읽음 결과는 저장소의 방 스트림으로만 받는다. 화면에 사본을 두지 않는다.
final chatReadViewModelProvider = Provider.autoDispose<ChatReadViewModel>((
  ref,
) {
  final model = ChatReadViewModel(ref.watch(chatRepositoryProvider));
  ref.onDispose(model.dispose);
  return model;
}, dependencies: [chatRepositoryProvider]);

class ChatReadViewModel {
  ChatReadViewModel(this._repository);
  final ChatRepository? _repository;
  bool _active = true;

  /// [throughMessageId]를 주면 화면에 보인 그 메시지까지만 읽는다.
  void markVisible(ChatRoom room, {String? throughMessageId}) {
    if (!_active || room.messages.isEmpty) return;
    try {
      _repository?.markRead(room.id, throughMessageId ?? room.messages.last.id);
    } on ChatException catch (error) {
      // 세션 gate는 scope 재빌드보다 먼저 핸들을 폐기한다.
      // 그 사이 완료된 이전 프레임의 명령은 저장소가 거절한 채로 버린다.
      if (error.reason != ChatFailure.sessionEnded) rethrow;
    }
  }

  void dispose() => _active = false;
}

final chatInboxProvider = Provider.autoDispose<AsyncValue<List<ChatInboxItem>>>(
  (ref) {
    final repository = ref.watch(chatRepositoryProvider);
    final rooms = ref.watch(chatRoomsProvider);
    if (repository == null) {
      return const AsyncError(
        ChatException(ChatFailure.unavailable),
        StackTrace.empty,
      );
    }
    return rooms.whenData((rooms) {
      final actor = repository.actor;
      final items = [
        for (final room in rooms)
          ChatInboxItem(
            roomId: room.id,
            name: room.kind == ChatRoomKind.performance
                ? room.target.title
                : actor.teamId == room.target.host.id
                ? room.target.applicant.name
                : room.target.host.name,
            subtitle: room.target.title,
            message: room.messages.isEmpty
                ? '아직 메시지가 없어요.'
                : room.messages.last.text,
            // 명세 없음: 메시지 없는 방은 마지막에 두며 생성 시각을 추정하지 않는다.
            updatedAt: room.messages.isEmpty ? null : room.messages.last.sentAt,
            tab: room.kind == ChatRoomKind.performance
                ? ChatInboxTab.concert
                : actor.teamId == room.target.host.id
                ? ChatInboxTab.received
                : ChatInboxTab.sent,
            unreadCount: room.unreadCount,
            statusLabel: switch (room.decision) {
              InquiryDecision.rejected => '거절됨',
              InquiryDecision.pending || InquiryDecision.accepted => null,
            },
          ),
      ];
      items.sort((a, b) {
        final time = switch ((a.updatedAt, b.updatedAt)) {
          (null, null) => 0,
          (null, _) => 1,
          (_, null) => -1,
          (final DateTime a, final DateTime b) => b.compareTo(a),
        };
        return time == 0 ? a.roomId.compareTo(b.roomId) : time;
      });
      return List.unmodifiable(items);
    });
  },
  dependencies: [chatRepositoryProvider, chatRoomsProvider],
);
