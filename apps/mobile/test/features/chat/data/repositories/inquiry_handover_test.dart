import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/chat_room.dart';

void main() {
  late FakeChatStore store;
  late ChatRepository previous;
  late ChatRepository successor;
  late ChatRepository host;
  late ChatRoom inquiry;

  const hostMember = ChatActor(
    id: 'fake-host-member',
    teamId: 'fake-host',
    name: '오프비트 팀원',
    role: ChatRole.member,
  );

  setUp(() async {
    store = FakeChatStore(
      actors: [...ChatDemoFixture.actors, hostMember],
      clock: () => DateTime.utc(2026, 11, 28, 12),
    );
    previous = store.bind(ChatDemoFixture.applicant.id);
    successor = store.bind(ChatDemoFixture.member.id);
    host = store.bind(ChatDemoFixture.host.id);
    inquiry = await previous.openInquiry(ChatDemoFixture.target);
  });

  tearDown(() => store.dispose());

  test('위임은 열린 문의방 양쪽 권한을 갱신하고 기존 작성자를 보존한다', () async {
    await previous.send(inquiry.id, 'before transfer');
    final before = await previous.watchRoom(inquiry.id).first;
    final revoked = previous
        .watchRoom(inquiry.id)
        .firstWhere((room) => !room.access.canSend);
    final granted = successor
        .watchRoom(inquiry.id)
        .firstWhere((room) => room.access.canSend);

    store.applyLeaderHandover(
      previousLeaderId: previous.actor.id,
      nextLeaderId: successor.actor.id,
      expectedRevision: previous.actor.roleRevision,
    );

    final oldRoom = await revoked;
    final newRoom = await granted;
    expect(oldRoom.id, inquiry.id);
    expect(newRoom.id, inquiry.id);
    expect(oldRoom.messages.first, same(before.messages.single));
    expect(newRoom.messages.first.authorId, ChatDemoFixture.applicant.id);
    expect(newRoom.messages.last.kind, ChatMessageKind.handover);
    expect(oldRoom.messages.last.id, newRoom.messages.last.id);
    expect(newRoom.messages.last.authorId, ChatDemoFixture.member.id);
    expect(previous.actor.role, ChatRole.member);
    expect(successor.actor.role, ChatRole.leader);
  });

  test('기존 핸들의 stale 전송은 거부하고 신임은 같은 문의방에서 전송한다', () async {
    store.applyLeaderHandover(
      previousLeaderId: previous.actor.id,
      nextLeaderId: successor.actor.id,
      expectedRevision: previous.actor.roleRevision,
    );

    await expectLater(
      previous.send(inquiry.id, 'stale draft'),
      throwsA(
        isA<ChatException>().having(
          (error) => error.reason,
          'reason',
          ChatFailure.forbidden,
        ),
      ),
    );
    final reopened = await successor.openInquiry(ChatDemoFixture.target);
    await successor.send(reopened.id, 'after transfer');

    final room = await successor.watchRoom(inquiry.id).first;
    expect(reopened.id, inquiry.id);
    expect(room.messages.last.authorId, ChatDemoFixture.member.id);
    expect(room.messages.last.text, 'after transfer');
    expect(
      room.messages
          .where((message) => message.kind == ChatMessageKind.text)
          .length,
      1,
    );
    expect((await host.rooms().first).map((room) => room.id), [inquiry.id]);
  });

  test('대표자를 반복 위임해도 현재 대표자 한 명만 작성한다', () async {
    for (final (from, to) in [
      (previous, successor),
      (successor, previous),
      (previous, successor),
    ]) {
      store.applyLeaderHandover(
        previousLeaderId: from.actor.id,
        nextLeaderId: to.actor.id,
        expectedRevision: from.actor.roleRevision,
      );
      expect(from.actor.role, ChatRole.member);
      expect(to.actor.role, ChatRole.leader);
      await expectLater(
        from.send(inquiry.id, 'rejected'),
        throwsA(isA<ChatException>()),
      );
      await to.send(inquiry.id, to.actor.id);
    }

    final room = await host.watchRoom(inquiry.id).first;
    expect(
      room.messages
          .where((message) => message.kind == ChatMessageKind.text)
          .map((message) => message.authorId),
      [
        ChatDemoFixture.member.id,
        ChatDemoFixture.applicant.id,
        ChatDemoFixture.member.id,
      ],
    );
    expect(host.actor.role, ChatRole.leader);
    expect(room.access.canSend, isTrue);
  });

  for (final (name, fromId, toId) in [
    ('팀원 요청', ChatDemoFixture.member.id, ChatDemoFixture.applicant.id),
    ('다른 팀 후임', ChatDemoFixture.applicant.id, hostMember.id),
    ('없는 후임', ChatDemoFixture.applicant.id, 'missing'),
    ('없는 전임', 'missing', ChatDemoFixture.member.id),
    ('자기 자신', ChatDemoFixture.applicant.id, ChatDemoFixture.applicant.id),
  ]) {
    test('$name 위임을 거부하고 기존 역할과 대화를 유지한다', () async {
      await previous.send(inquiry.id, 'retained');
      final before = await host.watchRoom(inquiry.id).first;

      expect(
        () => store.applyLeaderHandover(
          previousLeaderId: fromId,
          nextLeaderId: toId,
          expectedRevision: 0,
        ),
        throwsA(isA<ChatException>()),
      );

      final after = await host.watchRoom(inquiry.id).first;
      expect(previous.actor.role, ChatRole.leader);
      expect(successor.actor.role, ChatRole.member);
      expect(after.id, before.id);
      expect(after.messages.single, same(before.messages.single));
      expect(after.access.canDecide, before.access.canDecide);
    });
  }

  test('이미 적용한 stale 이벤트를 거부하고 새 대표자를 유지한다', () async {
    store.applyLeaderHandover(
      previousLeaderId: previous.actor.id,
      nextLeaderId: successor.actor.id,
      expectedRevision: previous.actor.roleRevision,
    );

    expect(
      () => store.applyLeaderHandover(
        previousLeaderId: previous.actor.id,
        nextLeaderId: successor.actor.id,
        expectedRevision: previous.actor.roleRevision,
      ),
      throwsA(isA<ChatException>()),
    );

    expect(previous.actor.role, ChatRole.member);
    expect(successor.actor.role, ChatRole.leader);
    expect((await successor.rooms().first).single.id, inquiry.id);
  });

  test('세션 폐기 후 이벤트와 이전 핸들은 거부되고 새 세션은 비어 있다', () async {
    await previous.send(inquiry.id, 'old session');
    store.applyLeaderHandover(
      previousLeaderId: previous.actor.id,
      nextLeaderId: successor.actor.id,
      expectedRevision: previous.actor.roleRevision,
    );
    store.dispose();

    expect(
      () => store.applyLeaderHandover(
        previousLeaderId: ChatDemoFixture.member.id,
        nextLeaderId: ChatDemoFixture.applicant.id,
        expectedRevision: 1,
      ),
      throwsA(
        isA<ChatException>().having(
          (error) => error.reason,
          'reason',
          ChatFailure.sessionEnded,
        ),
      ),
    );
    await expectLater(
      successor.send(inquiry.id, 'late'),
      throwsA(isA<ChatException>()),
    );
    final fresh = FakeChatStore(actors: ChatDemoFixture.actors);
    addTearDown(fresh.dispose);
    final freshActor = fresh.bind(ChatDemoFixture.applicant.id);
    expect(freshActor.actor.role, ChatRole.leader);
    expect(await freshActor.rooms().first, isEmpty);
  });

  test('대표직이 돌아와도 이전 임기의 이벤트는 거부하고 새 이벤트만 적용한다', () async {
    final revision = previous.actor.roleRevision;
    store.applyLeaderHandover(
      previousLeaderId: previous.actor.id,
      nextLeaderId: successor.actor.id,
      expectedRevision: revision,
    );
    store.applyLeaderHandover(
      previousLeaderId: successor.actor.id,
      nextLeaderId: previous.actor.id,
      expectedRevision: successor.actor.roleRevision,
    );
    expect(previous.actor.role, ChatRole.leader);
    expect(previous.actor.roleRevision, 2);
    expect(
      () => store.applyLeaderHandover(
        previousLeaderId: previous.actor.id,
        nextLeaderId: successor.actor.id,
        expectedRevision: revision,
      ),
      throwsA(
        isA<ChatException>().having(
          (error) => error.reason,
          'reason',
          ChatFailure.forbidden,
        ),
      ),
    );
    expect((await previous.watchRoom(inquiry.id).first).messages.length, 2);
    store.applyLeaderHandover(
      previousLeaderId: previous.actor.id,
      nextLeaderId: successor.actor.id,
      expectedRevision: previous.actor.roleRevision,
    );
    expect(previous.actor.role, ChatRole.member);
    expect(successor.actor.role, ChatRole.leader);
    expect((await successor.watchRoom(inquiry.id).first).messages.length, 3);
  });
}
