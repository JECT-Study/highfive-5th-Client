import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/models/chat_read_cursor.dart';

void main() {
  const messages = [
    (id: '1', authorId: 'other'),
    (id: '2', authorId: 'me'),
    (id: '3', authorId: 'other'),
  ];

  test('읽기 전에는 다른 사람이 보낸 메시지만 센다', () {
    final cursor = ChatReadCursor();
    expect(cursor.unreadCount('a', messages, 'me'), 2);
    expect(cursor.unreadCount('a', messages, 'other'), 1);
  });

  test('실제 보인 마지막 메시지까지만 읽고 뒤에 도착한 메시지는 남긴다', () {
    final cursor = ChatReadCursor().markVisible('a', ['1']);
    expect(cursor.unreadCount('a', messages, 'me'), 1);
  });

  test('한 방을 읽어도 다른 방과 다른 사용자 커서는 바뀌지 않는다', () {
    final me = ChatReadCursor().markVisible('a', ['1', '2', '3']);
    final otherUser = ChatReadCursor();
    expect(me.unreadCount('a', messages, 'me'), 0);
    expect(me.unreadCount('b', messages, 'me'), 2);
    expect(otherUser.unreadCount('a', messages, 'me'), 2);
  });

  test('늦은 과거 프레임은 이미 읽은 위치를 되돌리지 않는다', () {
    final cursor = ChatReadCursor()
        .markVisible('a', ['1', '2', '3'])
        .markVisible('a', ['1']);
    expect(cursor.unreadCount('a', messages, 'me'), 0);
  });
}
