import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';

const _otherLeader = ChatActor(
  id: 'other-leader',
  teamId: 'other-team',
  name: '다른 팀 대표',
  role: ChatRole.leader,
);

InquiryTarget _target(String postId, String concertId) => InquiryTarget(
  postId: postId,
  concertId: concertId,
  title: '다른 공연',
  details: const [],
  host: ChatDemoFixture.target.host,
  applicant: const InquiryTeam(id: 'other-team', name: '다른 팀'),
);

void main() {
  late FakeChatStore store;
  late ChatRepository oldLeader;
  late ChatRepository nextLeader;
  late ChatRepository host;
  late ChatRoom inquiry;
  late ChatRoom concert;

  final forbidden = throwsA(
    isA<ChatException>().having(
      (error) => error.reason,
      'reason',
      ChatFailure.forbidden,
    ),
  );

  setUp(() async {
    store = FakeChatStore(
      actors: [
        ...ChatDemoFixture.actors,
        ChatDemoFixture.hostMember,
        _otherLeader,
      ],
      clock: () => DateTime.utc(2026, 11, 28, 12),
    );
    oldLeader = store.bind(ChatDemoFixture.applicant.id);
    nextLeader = store.bind(ChatDemoFixture.member.id);
    host = store.bind(ChatDemoFixture.host.id);
    inquiry = await oldLeader.openInquiry(ChatDemoFixture.target);
    await host.decideInquiry(inquiry.id, InquiryDecision.accepted);
    concert = (await host.rooms().first).singleWhere(
      (room) => room.kind == ChatRoomKind.performance,
    );
  });
  tearDown(() => store.dispose());

  test('공연방 위임은 전체 roster와 열린 양쪽 구독을 함께 갱신한다', () async {
    await oldLeader.send(concert.id, 'before handover');
    final before = await oldLeader.watchRoom(concert.id).first;
    final oldUpdate = oldLeader
        .watchRoom(concert.id)
        .firstWhere((room) => !room.access.canSend);
    final nextUpdate = nextLeader
        .watchRoom(concert.id)
        .firstWhere((room) => room.access.canSend);
    final inboxUpdate = nextLeader.rooms().firstWhere(
      (rooms) => rooms.every((room) => room.access.canSend),
    );

    store.applyLeaderHandover(
      previousLeaderId: oldLeader.actor.id,
      nextLeaderId: nextLeader.actor.id,
      expectedRevision: oldLeader.actor.roleRevision,
    );

    final oldSnapshot = await oldUpdate;
    final nextSnapshot = await nextUpdate;
    expect(oldSnapshot.id, concert.id);
    expect(nextSnapshot.id, concert.id);
    expect(nextSnapshot.messages.first, same(before.messages.single));
    expect(before.messages.single.authorId, ChatDemoFixture.applicant.id);
    expect(before.messages.single.authorName, ChatDemoFixture.applicant.name);
    expect(nextSnapshot.participants.map((actor) => (actor.id, actor.role)), [
      (ChatDemoFixture.applicant.id, ChatRole.member),
      (ChatDemoFixture.host.id, ChatRole.leader),
      (ChatDemoFixture.member.id, ChatRole.leader),
      (ChatDemoFixture.hostMember.id, ChatRole.member),
    ]);
    expect((await inboxUpdate).map((room) => room.id).toSet(), {
      inquiry.id,
      concert.id,
    });
    await expectLater(oldLeader.send(concert.id, 'stale draft'), forbidden);
    await nextLeader.send(concert.id, 'new leader message');
    final sent = await nextLeader.watchRoom(concert.id).first;
    expect(sent.messages.last.authorId, ChatDemoFixture.member.id);
    expect(sent.messages.last.authorName, ChatDemoFixture.member.name);
    expect(
      sent.messages
          .where((message) => message.kind == ChatMessageKind.text)
          .map((message) => message.text),
      ['before handover', 'new leader message'],
    );
  });

  test('한 팀의 위임은 다른 공연의 방과 메시지 및 다른 팀 역할을 바꾸지 않는다', () async {
    final other = store.bind(_otherLeader.id);
    final otherInquiry = await other.openInquiry(
      _target('other-post', 'other-show'),
    );
    await host.decideInquiry(otherInquiry.id, InquiryDecision.accepted);
    final otherConcert = (await other.rooms().first).singleWhere(
      (room) => room.kind == ChatRoomKind.performance,
    );
    await other.send(otherConcert.id, 'unrelated');
    final before = await other.watchRoom(otherConcert.id).first;

    store.applyLeaderHandover(
      previousLeaderId: oldLeader.actor.id,
      nextLeaderId: nextLeader.actor.id,
      expectedRevision: oldLeader.actor.roleRevision,
    );

    final after = await other.watchRoom(otherConcert.id).first;
    expect(after.id, before.id);
    expect(after.messages, before.messages);
    expect(after.access.canSend, isTrue);
    expect(other.actor, same(_otherLeader));
    expect(host.actor, same(ChatDemoFixture.host));
    expect((await other.watchRoom(otherInquiry.id).first).messages.length, 1);
    await host.send(concert.id, 'host still sends');
    expect(
      (await host.watchRoom(concert.id).first).messages.last.authorId,
      ChatDemoFixture.host.id,
    );
  });

  test('주최 대표자의 stale 결정은 거부하고 신임만 결정한다', () async {
    final pending = await store
        .bind(_otherLeader.id)
        .openInquiry(_target('pending', 'pending-show'));
    final newHost = store.bind(ChatDemoFixture.hostMember.id);
    final revoked = host
        .watchRoom(pending.id)
        .firstWhere((room) => !room.access.canDecide);
    final granted = newHost
        .watchRoom(pending.id)
        .firstWhere((room) => room.access.canDecide);

    store.applyLeaderHandover(
      previousLeaderId: host.actor.id,
      nextLeaderId: newHost.actor.id,
      expectedRevision: host.actor.roleRevision,
    );

    await revoked;
    await granted;
    await expectLater(
      host.decideInquiry(pending.id, InquiryDecision.accepted),
      forbidden,
    );
    expect(await newHost.membershipGrant(pending.id), isNull);
    final resolved = await newHost.decideInquiry(
      pending.id,
      InquiryDecision.accepted,
    );
    expect(resolved.decision, InquiryDecision.accepted);
    expect(resolved.messages.last.kind, ChatMessageKind.invitation);
    expect(resolved.messages.last.authorId, ChatDemoFixture.hostMember.id);
    // 이미 확정된 문의에도 전임의 동일 결정 재시도를 허용하지 않는다.
    await expectLater(
      host.decideInquiry(inquiry.id, InquiryDecision.accepted),
      forbidden,
    );
  });

  test('공연방 반복 위임은 방과 기존 이력을 보존하고 매번 전임을 차단한다', () async {
    for (final (from, to) in [
      (oldLeader, nextLeader),
      (nextLeader, oldLeader),
      (oldLeader, nextLeader),
    ]) {
      store.applyLeaderHandover(
        previousLeaderId: from.actor.id,
        nextLeaderId: to.actor.id,
        expectedRevision: from.actor.roleRevision,
      );
      await expectLater(from.send(concert.id, 'stale'), forbidden);
      await to.send(concert.id, to.actor.id);
    }
    final room = await host.watchRoom(concert.id).first;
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
    expect(
      room.messages
          .where((message) => message.kind == ChatMessageKind.handover)
          .length,
      3,
    );
    expect((await nextLeader.rooms().first).map((room) => room.id).toSet(), {
      inquiry.id,
      concert.id,
    });
  });

  test('시간 공급 중 세션이 폐기되면 위임 직전에 다시 거부한다', () async {
    late FakeChatStore interrupted;
    interrupted = FakeChatStore(
      actors: ChatDemoFixture.actors,
      clock: () {
        interrupted.dispose();
        return DateTime.utc(2026, 11, 28);
      },
    );
    addTearDown(interrupted.dispose);
    expect(
      () => interrupted.applyLeaderHandover(
        previousLeaderId: ChatDemoFixture.applicant.id,
        nextLeaderId: ChatDemoFixture.member.id,
        expectedRevision: 0,
      ),
      throwsA(
        isA<ChatException>().having(
          (error) => error.reason,
          'reason',
          ChatFailure.sessionEnded,
        ),
      ),
    );
  });

  test('위임 안내 구성에 실패하면 두 역할 모두 변경하지 않는다', () {
    final interrupted = FakeChatStore(
      actors: ChatDemoFixture.actors,
      clock: () => throw StateError('clock refused'),
    );
    addTearDown(interrupted.dispose);
    expect(
      () => interrupted.applyLeaderHandover(
        previousLeaderId: ChatDemoFixture.applicant.id,
        nextLeaderId: ChatDemoFixture.member.id,
        expectedRevision: 0,
      ),
      throwsStateError,
    );
    expect(
      interrupted.bind(ChatDemoFixture.applicant.id).actor.role,
      ChatRole.leader,
    );
    expect(
      interrupted.bind(ChatDemoFixture.member.id).actor.role,
      ChatRole.member,
    );
  });

  for (final kind in ChatRoomKind.values) {
    for (final restored in [false, true]) {
      test('$kind 전송 시각 공급 중 임기가 바뀌면 커밋하지 않는다 restored=$restored', () async {
        var transfer = false;
        late FakeChatStore reentrant;
        reentrant = FakeChatStore(
          actors: [...ChatDemoFixture.actors, ChatDemoFixture.hostMember],
          clock: () {
            if (transfer) {
              transfer = false;
              reentrant.applyLeaderHandover(
                previousLeaderId: ChatDemoFixture.applicant.id,
                nextLeaderId: ChatDemoFixture.member.id,
                expectedRevision: 0,
              );
              if (restored) {
                reentrant.applyLeaderHandover(
                  previousLeaderId: ChatDemoFixture.member.id,
                  nextLeaderId: ChatDemoFixture.applicant.id,
                  expectedRevision: 1,
                );
              }
            }
            return DateTime.utc(2026, 11, 28);
          },
        );
        addTearDown(reentrant.dispose);
        final old = reentrant.bind(ChatDemoFixture.applicant.id);
        final inquiry = await old.openInquiry(ChatDemoFixture.target);
        if (kind == ChatRoomKind.performance) {
          await reentrant
              .bind(ChatDemoFixture.host.id)
              .decideInquiry(inquiry.id, InquiryDecision.accepted);
        }
        final room = (await old.rooms().first).singleWhere(
          (room) => room.kind == kind,
        );
        transfer = true;
        await expectLater(old.send(room.id, 'stale during clock'), forbidden);
        final snapshot = await old.watchRoom(room.id).first;
        expect(
          snapshot.messages.where(
            (message) => message.kind == ChatMessageKind.text,
          ),
          isEmpty,
        );
        expect(snapshot.messages.last.kind, ChatMessageKind.handover);
        expect(
          snapshot.messages.map((message) => message.id).toSet().length,
          snapshot.messages.length,
        );
      });
    }
  }

  for (final restored in [false, true]) {
    test('수락 시각 공급 중 임기가 바뀌면 공연방 생성을 거부한다 restored=$restored', () async {
      var transfer = false;
      late FakeChatStore reentrant;
      reentrant = FakeChatStore(
        actors: [...ChatDemoFixture.actors, ChatDemoFixture.hostMember],
        clock: () {
          if (transfer) {
            transfer = false;
            reentrant.applyLeaderHandover(
              previousLeaderId: ChatDemoFixture.host.id,
              nextLeaderId: ChatDemoFixture.hostMember.id,
              expectedRevision: 0,
            );
            if (restored) {
              reentrant.applyLeaderHandover(
                previousLeaderId: ChatDemoFixture.hostMember.id,
                nextLeaderId: ChatDemoFixture.host.id,
                expectedRevision: 1,
              );
            }
          }
          return DateTime.utc(2026, 11, 28);
        },
      );
      addTearDown(reentrant.dispose);
      final old = reentrant.bind(ChatDemoFixture.host.id);
      final room = await reentrant
          .bind(ChatDemoFixture.applicant.id)
          .openInquiry(ChatDemoFixture.target);
      transfer = true;
      await expectLater(
        old.decideInquiry(room.id, InquiryDecision.accepted),
        forbidden,
      );
      expect(await old.membershipGrant(room.id), isNull);
      expect((await old.rooms().first).map((room) => room.kind), [
        ChatRoomKind.inquiry,
      ]);
      final successor = reentrant.bind(
        restored ? ChatDemoFixture.host.id : ChatDemoFixture.hostMember.id,
      );
      final accepted = await successor.decideInquiry(
        room.id,
        InquiryDecision.accepted,
      );
      expect(accepted.decision, InquiryDecision.accepted);
      expect(accepted.messages.map((message) => message.kind), [
        ChatMessageKind.handover,
        if (restored) ChatMessageKind.handover,
        ChatMessageKind.invitation,
      ]);
      expect(
        accepted.messages.map((message) => message.id).toSet().length,
        restored ? 3 : 2,
      );
      expect(accepted.messages.last.authorId, successor.actor.id);
    });
  }
}
