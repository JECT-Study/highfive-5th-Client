import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/chat_room.dart';

void main() {
  test('늦은 markRead는 커서를 뒤로 돌리지 않고 표시 후 수신만 미확인으로 남긴다', () async {
    final store = FakeChatStore(actors: ChatDemoFixture.actors);
    addTearDown(store.dispose);
    final host = store.bind(ChatDemoFixture.host.id);
    final applicant = store.bind(ChatDemoFixture.applicant.id);
    final room = await applicant.openInquiry(ChatDemoFixture.target);
    await host.send(room.id, '첫 수신');
    final oldFrame = await applicant.watchRoom(room.id).first;
    await host.send(room.id, '두 번째 수신');
    final currentFrame = await applicant.watchRoom(room.id).first;

    applicant.markRead(room.id, currentFrame.messages.last.id);
    applicant.markRead(room.id, oldFrame.messages.last.id);
    await host.send(room.id, '표시 후 수신');
    await applicant.send(room.id, '내 발신');

    expect((await applicant.watchRoom(room.id).first).unreadCount, 1);
    expect((await applicant.rooms().first).single.unreadCount, 1);
    expect((await host.watchRoom(room.id).first).unreadCount, 1);
  });

  test('다른 방 메시지 ID로 읽음 처리할 수 없고 방별 미확인 수가 유지된다', () async {
    final store = FakeChatStore(actors: ChatDemoFixture.actors);
    addTearDown(store.dispose);
    final host = store.bind(ChatDemoFixture.host.id);
    final applicant = store.bind(ChatDemoFixture.applicant.id);
    final room = await applicant.openInquiry(ChatDemoFixture.target);
    final other = await applicant.openInquiry(
      InquiryTarget(
        postId: 'other',
        concertId: 'other-concert',
        title: '다른 공고',
        details: const [],
        host: ChatDemoFixture.target.host,
        applicant: ChatDemoFixture.target.applicant,
      ),
    );
    await host.send(room.id, '원래 방');
    await host.send(other.id, '다른 방');
    final wrongMessage =
        (await applicant.watchRoom(other.id).first).messages.last.id;

    expect(
      () => applicant.markRead(room.id, wrongMessage),
      throwsA(isA<ChatException>()),
    );
    expect((await applicant.watchRoom(room.id).first).unreadCount, 1);
    expect((await applicant.watchRoom(other.id).first).unreadCount, 1);
  });

  test('세션 폐기 후 보관한 핸들의 markRead도 거부한다', () async {
    final store = FakeChatStore(actors: ChatDemoFixture.actors);
    final host = store.bind(ChatDemoFixture.host.id);
    final applicant = store.bind(ChatDemoFixture.applicant.id);
    final room = await applicant.openInquiry(ChatDemoFixture.target);
    await host.send(room.id, '세션 내 수신');
    final snapshot = await applicant.watchRoom(room.id).first;
    store.dispose();

    expect(
      () => applicant.markRead(room.id, snapshot.messages.last.id),
      throwsA(
        isA<ChatException>().having(
          (error) => error.reason,
          'reason',
          ChatFailure.sessionEnded,
        ),
      ),
    );
  });
}
