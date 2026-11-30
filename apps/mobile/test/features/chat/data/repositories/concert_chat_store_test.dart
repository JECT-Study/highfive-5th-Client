import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';

const thirdLeader = ChatActor(
  id: 'third-leader',
  teamId: 'third',
  name: '세 번째 팀 대표',
  role: ChatRole.leader,
);
const thirdMember = ChatActor(
  id: 'third-member',
  teamId: 'third',
  name: '세 번째 팀원',
  role: ChatRole.member,
);
const hostMember = ChatActor(
  id: 'host-member',
  teamId: 'fake-host',
  name: '주최 팀원',
  role: ChatRole.member,
);
const outsider = ChatActor(
  id: 'outsider',
  teamId: 'outsider-team',
  name: '외부인',
  role: ChatRole.leader,
);

InquiryTarget inquiry({
  String postId = 'second-post',
  String concertId = 'fake-concert',
  InquiryTeam applicant = const InquiryTeam(id: 'third', name: '세 번째 밴드'),
}) => InquiryTarget(
  postId: postId,
  concertId: concertId,
  title: '합동 공연',
  details: const [],
  host: ChatDemoFixture.target.host,
  applicant: applicant,
);

Future<ChatRoom> performance(ChatRepository repository) async =>
    (await repository.rooms().first).singleWhere(
      (room) => room.kind == ChatRoomKind.performance,
    );

void main() {
  late FakeChatStore store;
  late ChatRepository host;
  late ChatRepository applicant;

  setUp(() {
    store = FakeChatStore(
      actors: [
        ...ChatDemoFixture.actors,
        thirdLeader,
        thirdMember,
        hostMember,
        outsider,
      ],
      clock: () => DateTime.utc(2026, 11, 28, 12),
    );
    host = store.bind(ChatDemoFixture.host.id);
    applicant = store.bind(ChatDemoFixture.applicant.id);
  });
  tearDown(() => store.dispose());

  test('대기와 거절은 공연방을 만들지 않고 수락된 합류만 공연방을 만든다', () async {
    final pending = await applicant.openInquiry(ChatDemoFixture.target);
    expect(pending.participants, isEmpty);
    expect(
      (await host.rooms().first).where(
        (room) => room.kind == ChatRoomKind.performance,
      ),
      isEmpty,
    );
    await host.decideInquiry(pending.id, InquiryDecision.rejected);
    expect((await applicant.watchRoom(pending.id).first).participants, isEmpty);
    expect(
      (await host.rooms().first).where(
        (room) => room.kind == ChatRoomKind.performance,
      ),
      isEmpty,
    );
    final accepted = await store.bind(thirdLeader.id).openInquiry(inquiry());
    await host.decideInquiry(accepted.id, InquiryDecision.accepted);
    final room = await performance(host);
    expect(room.teams.map((team) => team.id), ['fake-host', 'third']);
    expect(room.participants.map((actor) => actor.id).toSet(), {
      ChatDemoFixture.host.id,
      hostMember.id,
      thirdLeader.id,
      thirdMember.id,
    });
  });

  test('같은 공연의 여러 공고 수락과 재요청은 기존 방과 이력을 보존한다', () async {
    final firstInquiry = await applicant.openInquiry(ChatDemoFixture.target);
    await host.decideInquiry(firstInquiry.id, InquiryDecision.accepted);
    final first = await performance(host);
    await host.send(first.id, '리허설을 준비해 주세요');
    final history = await host.watchRoom(first.id).first;
    final nextInquiry = await applicant.openInquiry(
      inquiry(applicant: ChatDemoFixture.target.applicant),
    );
    await host.decideInquiry(nextInquiry.id, InquiryDecision.accepted);
    await host.decideInquiry(nextInquiry.id, InquiryDecision.accepted);
    final current = await performance(host);
    expect(current.id, first.id);
    expect(current.messages.single.id, history.messages.single.id);
    expect(current.messages.single.authorName, ChatDemoFixture.host.name);
    expect(current.teams.map((team) => team.id), [
      'fake-host',
      'fake-applicant',
    ]);
    expect(first.messages, isEmpty);
  });

  test('새 밴드 수락은 같은 방의 전체 roster와 구독을 확장한다', () async {
    final firstInquiry = await applicant.openInquiry(ChatDemoFixture.target);
    await host.decideInquiry(firstInquiry.id, InquiryDecision.accepted);
    final first = await performance(host);
    final pending = await store.bind(thirdLeader.id).openInquiry(inquiry());
    final snapshots = <ChatRoom>[];
    final subscription = host.watchRoom(first.id).listen(snapshots.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();
    expect(snapshots.last.teams.length, 2);
    final before = snapshots.length;
    await host.decideInquiry(pending.id, InquiryDecision.accepted);
    await pumpEventQueue();
    expect(snapshots.length, greaterThan(before));
    final room = snapshots.last;
    expect(room.teams.length, 3);
    expect(room.id, first.id);
    expect(room.participants.map((actor) => actor.id).toSet(), {
      ...ChatDemoFixture.actors.map((actor) => actor.id),
      hostMember.id,
      thirdLeader.id,
      thirdMember.id,
    });
    expect((await performance(store.bind(thirdMember.id))).id, first.id);
    expect(first.teams.length, 2);
  });

  test('전체 참여 팀원은 읽지만 대표자만 전송하고 외부인은 모든 접근을 거부한다', () async {
    final initial = await applicant.openInquiry(ChatDemoFixture.target);
    await host.decideInquiry(initial.id, InquiryDecision.accepted);
    final room = await performance(host);
    final member = store.bind(ChatDemoFixture.member.id);
    final received = member
        .watchRoom(room.id)
        .firstWhere((room) => room.messages.isNotEmpty);
    await applicant.send(room.id, '공연 순서 확인');
    expect(
      (await received).messages.single.authorId,
      ChatDemoFixture.applicant.id,
    );
    expect((await member.watchRoom(room.id).first).access.canSend, isFalse);
    final forbidden = throwsA(
      isA<ChatException>().having(
        (error) => error.reason,
        'reason',
        ChatFailure.forbidden,
      ),
    );
    await expectLater(member.send(room.id, '위조 전송'), forbidden);
    final stranger = store.bind(outsider.id);
    expect(await stranger.rooms().first, isEmpty);
    await expectLater(stranger.watchRoom(room.id).first, forbidden);
    await expectLater(stranger.send(room.id, '위조 전송'), forbidden);
    final sentId = (await host.watchRoom(room.id).first).messages.single.id;
    expect(() => stranger.markRead(room.id, sentId), forbidden);
    member.markRead(room.id, sentId);
    await expectLater(
      host.decideInquiry(room.id, InquiryDecision.accepted),
      forbidden,
    );
    expect((await host.watchRoom(room.id).first).messages.length, 1);
  });

  test('거절된 잘못된 주최팀 문의는 실제 주최팀 문의를 막지 않는다', () async {
    final wrong = await applicant.openInquiry(
      InquiryTarget(
        postId: 'wrong-host',
        concertId: ChatDemoFixture.target.concertId,
        title: '잘못된 주최',
        details: const [],
        host: const InquiryTeam(id: 'third', name: '세 번째 밴드'),
        applicant: ChatDemoFixture.target.applicant,
      ),
    );
    await store
        .bind(thirdLeader.id)
        .decideInquiry(wrong.id, InquiryDecision.rejected);
    final right = await applicant.openInquiry(ChatDemoFixture.target);
    await host.decideInquiry(right.id, InquiryDecision.accepted);
    expect((await performance(host)).target.host.id, 'fake-host');
    await expectLater(
      store
          .bind(thirdLeader.id)
          .openInquiry(
            InquiryTarget(
              postId: 'after-accept',
              concertId: ChatDemoFixture.target.concertId,
              title: '다른 주최',
              details: const [],
              host: ChatDemoFixture.target.applicant,
              applicant: const InquiryTeam(id: 'third', name: '세 번째 밴드'),
            ),
          ),
      throwsA(isA<ChatException>()),
    );
  });

  test('공연방이 생긴 뒤 다른 주최팀의 수락은 권한·합류 기록 전에 거부한다', () async {
    final third = store.bind(thirdLeader.id);
    final other = await third.openInquiry(
      InquiryTarget(
        postId: 'other-host',
        concertId: ChatDemoFixture.target.concertId,
        title: '다른 주최',
        details: const [],
        host: ChatDemoFixture.target.applicant,
        applicant: const InquiryTeam(id: 'third', name: '세 번째 밴드'),
      ),
    );
    final right = await applicant.openInquiry(ChatDemoFixture.target);
    await host.decideInquiry(right.id, InquiryDecision.accepted);
    await expectLater(
      applicant.decideInquiry(other.id, InquiryDecision.accepted),
      throwsA(
        isA<ChatException>().having(
          (error) => error.reason,
          'reason',
          ChatFailure.forbidden,
        ),
      ),
    );
    final room = await performance(host);
    expect(room.joins.map((join) => join.team.id), ['fake-applicant']);
    expect(room.teams.map((team) => team.id), ['fake-host', 'fake-applicant']);
    expect((await applicant.watchRoom(other.id).first).membershipGrant, isNull);
  });

  test('늦게 합류한 밴드 안내는 기존 대화 뒤 합류 당시 인원으로 기록된다', () async {
    final initial = await applicant.openInquiry(ChatDemoFixture.target);
    await host.decideInquiry(initial.id, InquiryDecision.accepted);
    final room = await performance(host);
    await host.send(room.id, '첫 팀과 나눈 대화');
    final pending = await store.bind(thirdLeader.id).openInquiry(inquiry());
    await host.decideInquiry(pending.id, InquiryDecision.accepted);
    final joined = (await host.watchRoom(room.id).first).joins;
    expect(joined.map((join) => join.team.id), ['fake-applicant', 'third']);
    expect(joined.first.afterMessageId, isNull);
    expect(
      joined.last.afterMessageId,
      (await host.watchRoom(room.id).first).messages.single.id,
    );
    expect(joined.last.memberCount, 2);
    expect((await applicant.watchRoom(initial.id).first).joins, isEmpty);
  });

  test('공연방도 actor별 읽음 커서와 폐기된 세션 방어를 사용한다', () async {
    final initial = await applicant.openInquiry(ChatDemoFixture.target);
    await host.decideInquiry(initial.id, InquiryDecision.accepted);
    final room = await performance(host);
    final member = store.bind(ChatDemoFixture.member.id);
    await host.send(room.id, '첫 메시지');
    final unread = await member.watchRoom(room.id).first;
    expect(unread.unreadCount, 1);
    member.markRead(room.id, unread.messages.last.id);
    expect((await member.watchRoom(room.id).first).unreadCount, 0);
    expect((await applicant.watchRoom(room.id).first).unreadCount, 1);
    store.dispose();
    await expectLater(
      member.watchRoom(room.id).first,
      throwsA(isA<ChatException>()),
    );
    await expectLater(
      host.send(room.id, '늦은 전송'),
      throwsA(isA<ChatException>()),
    );
  });

  test('같은 밴드가 참여해도 서로 다른 공연은 독립된 공연방이다', () async {
    for (final target in [
      ChatDemoFixture.target,
      inquiry(
        postId: 'other-concert-post',
        concertId: 'other-concert',
        applicant: ChatDemoFixture.target.applicant,
      ),
    ]) {
      final room = await applicant.openInquiry(target);
      await host.decideInquiry(room.id, InquiryDecision.accepted);
    }
    final rooms = (await host.rooms().first)
        .where((room) => room.kind == ChatRoomKind.performance)
        .toList();
    expect(rooms.length, 2);
    expect(rooms[0].id, isNot(rooms[1].id));
    await host.send(rooms[0].id, '첫 공연 전용');
    expect((await host.watchRoom(rooms[1].id).first).messages, isEmpty);
  });

  test('공연방 팀 이름은 거절된 과거 공고가 아닌 최초 수락 문의에서 보존한다', () async {
    final old = await applicant.openInquiry(
      inquiry(
        postId: 'old-name',
        applicant: const InquiryTeam(id: 'fake-applicant', name: '이전 이름'),
      ),
    );
    await host.decideInquiry(old.id, InquiryDecision.rejected);
    final accepted = await applicant.openInquiry(ChatDemoFixture.target);
    await host.decideInquiry(accepted.id, InquiryDecision.accepted);
    final room = await performance(host);
    expect(
      room.teams.singleWhere((team) => team.id == 'fake-applicant').name,
      ChatDemoFixture.target.applicant.name,
    );
  });
}
