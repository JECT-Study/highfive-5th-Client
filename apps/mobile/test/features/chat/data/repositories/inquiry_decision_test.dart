import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';

const _host = ChatActor(
  id: 'host-leader',
  teamId: 'host',
  name: '주최 대표',
  role: ChatRole.leader,
);
const _applicant = ChatActor(
  id: 'applicant-leader',
  teamId: 'applicant',
  name: '참여 대표',
  role: ChatRole.leader,
);
const _member = ChatActor(
  id: 'host-member',
  teamId: 'host',
  name: '주최 팀원',
  role: ChatRole.member,
);
const _stranger = ChatActor(
  id: 'stranger',
  teamId: 'unrelated',
  name: '다른 팀 대표',
  role: ChatRole.leader,
);
const _successor = ChatActor(
  id: 'another-applicant-leader',
  teamId: 'applicant',
  name: '참여팀 다른 대표',
  role: ChatRole.leader,
);
const _otherBand = ChatActor(
  id: 'other-band-leader',
  teamId: 'other-band',
  name: '다른 참여팀 대표',
  role: ChatRole.leader,
);

InquiryTarget _target({String postId = 'post', String concertId = 'concert'}) =>
    InquiryTarget(
      postId: postId,
      concertId: concertId,
      title: '공연',
      details: const [],
      host: const InquiryTeam(id: 'host', name: '주최 밴드'),
      applicant: const InquiryTeam(id: 'applicant', name: '참여 밴드'),
    );

void main() {
  late FakeChatStore store;
  late ChatRepository host;
  late ChatRepository applicant;
  late ChatRoom room;

  setUp(() async {
    store = FakeChatStore(
      actors: [_host, _applicant, _member, _stranger, _successor, _otherBand],
    );
    host = store.bind(_host.id);
    applicant = store.bind(_applicant.id);
    room = await applicant.openInquiry(_target());
  });
  tearDown(() => store.dispose());

  test('주최 대표만 수락·거절할 수 있으며 거부된 요청은 상태를 바꾸지 않는다', () async {
    for (final actorId in [_applicant.id, _member.id, _stranger.id]) {
      final actor = store.bind(actorId);
      for (final decision in [
        InquiryDecision.accepted,
        InquiryDecision.rejected,
      ]) {
        await expectLater(
          actor.decideInquiry(room.id, decision),
          throwsA(
            isA<ChatException>().having(
              (e) => e.reason,
              '권한',
              ChatFailure.forbidden,
            ),
          ),
        );
      }
    }
    final unchanged = await host.watchRoom(room.id).first;
    expect(unchanged.decision, InquiryDecision.pending);
    expect(unchanged.membershipGrant, isNull);
    expect(unchanged.messages, isEmpty);
  });

  test('수락 결정·초대 메시지·밴드 합류는 한 번의 관찰 상태로 함께 확정된다', () async {
    final next = applicant
        .watchRoom(room.id)
        .firstWhere((room) => room.decision == InquiryDecision.accepted);
    await Future.wait([
      host.decideInquiry(room.id, InquiryDecision.accepted),
      host.decideInquiry(room.id, InquiryDecision.accepted),
    ]);
    final accepted = await next;
    expect(accepted.messages.single.kind, ChatMessageKind.invitation);
    expect(accepted.membershipGrant!.concertId, 'concert');
    expect(accepted.membershipGrant!.applicantTeamId, 'applicant');
    expect((await host.watchRoom(room.id).first).access.canDecide, isFalse);
    final again = await host.decideInquiry(room.id, InquiryDecision.accepted);
    expect(again.messages.length, 1);
    expect(again.membershipGrant, same(accepted.membershipGrant));
  });

  test('거절은 합류 권한이나 초대 메시지를 생성하지 않는다', () async {
    await host.decideInquiry(room.id, InquiryDecision.rejected);
    final rejected = await host.decideInquiry(
      room.id,
      InquiryDecision.rejected,
    );
    expect(rejected.decision, InquiryDecision.rejected);
    expect(rejected.messages, isEmpty);
    expect(rejected.membershipGrant, isNull);
    expect(await applicant.membershipGrant(room.id), isNull);
  });

  test('확정 뒤 반대 결정은 충돌이며 기존 메시지와 권한을 유지한다', () async {
    await host.decideInquiry(room.id, InquiryDecision.accepted);
    await expectLater(
      host.decideInquiry(room.id, InquiryDecision.rejected),
      throwsA(
        isA<ChatException>().having(
          (e) => e.reason,
          '이미 확정',
          ChatFailure.decisionConflict,
        ),
      ),
    );
    final kept = await applicant.watchRoom(room.id).first;
    expect(kept.decision, InquiryDecision.accepted);
    expect(kept.messages.length, 1);
    expect(kept.membershipGrant, isNotNull);
  });

  test('다른 문의방의 결정과 공연 권한에는 영향을 주지 않는다', () async {
    final other = await applicant.openInquiry(
      _target(postId: 'other-post', concertId: 'other-concert'),
    );
    await host.decideInquiry(room.id, InquiryDecision.accepted);
    final untouched = await host.watchRoom(other.id).first;
    expect(untouched.decision, InquiryDecision.pending);
    expect(untouched.membershipGrant, isNull);
    expect(untouched.messages, isEmpty);
  });

  test('합류 권한의 동일성은 사람이나 공고가 아니라 공연과 참여 밴드다', () async {
    final successor = store.bind(_successor.id);
    final other = await successor.openInquiry(_target(postId: 'second-post'));
    await host.decideInquiry(room.id, InquiryDecision.accepted);
    await host.decideInquiry(other.id, InquiryDecision.accepted);
    expect(
      await host.membershipGrant(other.id),
      same(await applicant.membershipGrant(room.id)),
    );
    final otherBand = store.bind(_otherBand.id);
    final independent = await otherBand.openInquiry(
      InquiryTarget(
        postId: 'third-post',
        concertId: 'concert',
        title: '공연',
        details: const [],
        host: const InquiryTeam(id: 'host', name: '주최 밴드'),
        applicant: const InquiryTeam(id: 'other-band', name: '다른 밴드'),
      ),
    );
    await host.decideInquiry(independent.id, InquiryDecision.accepted);
    final independentGrant = await otherBand.membershipGrant(independent.id);
    expect(independentGrant!.applicantTeamId, 'other-band');
    expect(
      independentGrant,
      isNot(same(await applicant.membershipGrant(room.id))),
    );
  });

  test('폐기된 actor 핸들과 종료된 세션은 결정·권한 조회를 거부한다', () async {
    await host.decideInquiry(room.id, InquiryDecision.accepted);
    host.dispose();
    final ended = throwsA(
      isA<ChatException>().having(
        (e) => e.reason,
        '세션',
        ChatFailure.sessionEnded,
      ),
    );
    await expectLater(
      host.decideInquiry(room.id, InquiryDecision.accepted),
      ended,
    );
    store.dispose();
    await expectLater(applicant.membershipGrant(room.id), ended);
    final newStore = FakeChatStore(actors: [_host, _applicant]);
    addTearDown(newStore.dispose);
    final freshApplicant = newStore.bind(_applicant.id);
    final fresh = await freshApplicant.openInquiry(_target());
    expect(fresh.membershipGrant, isNull);
    expect(fresh.decision, InquiryDecision.pending);
  });
}
