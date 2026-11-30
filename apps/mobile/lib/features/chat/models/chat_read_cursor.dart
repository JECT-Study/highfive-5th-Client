/// 명세 없음: 세션 안에서 사용자별로 보존하는 로컬 읽음 위치.
///
/// 화면에 실제 그려진 스냅샷까지만 읽는다. 목록 조회나 방 이동 요청만으로
/// 호출하지 않는다. 메시지 순서는 저장소의 append 순서를 따른다.
class ChatReadCursor {
  ChatReadCursor() : _lastRead = const {};
  ChatReadCursor._(Map<String, String> lastRead)
    : _lastRead = Map.unmodifiable(lastRead);
  final Map<String, String> _lastRead;

  int unreadCount(
    String roomId,
    List<({String id, String authorId})> messages,
    String userId,
  ) {
    final cursor = _lastRead[roomId];
    final index = messages.indexWhere((message) => message.id == cursor);
    return messages
        .skip(index + 1)
        .where((message) => message.authorId != userId)
        .length;
  }

  ChatReadCursor markVisible(String roomId, List<String> messageIds) {
    if (messageIds.isEmpty) return this;
    final previous = _lastRead[roomId];
    // 늦게 완료된 과거 프레임이 읽은 위치를 되돌리지 않는다.
    if (previous != null && !messageIds.contains(previous)) return this;
    if (previous == messageIds.last) return this;
    return ChatReadCursor._({..._lastRead, roomId: messageIds.last});
  }
}
