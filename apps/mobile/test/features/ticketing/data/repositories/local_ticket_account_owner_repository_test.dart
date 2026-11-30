import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_account_owner.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';

const _host = (concertId: ticketPreviewConcertId, actorId: 'demo-host');
const _member = (concertId: ticketPreviewConcertId, actorId: 'demo-member-a');

void main() {
  late LocalTicketAccountOwnerRepository repository;

  setUp(() => repository = LocalTicketAccountOwnerRepository());
  tearDown(() => repository.dispose());

  test('주최 역할만으로 온라인 입금 권한을 얻지 않고 지정 후에만 얻는다', () {
    expect(
      repository
          .resolveActor(_host.concertId, _host.actorId)
          .canConfirmOnlineDeposit,
      isFalse,
    );

    repository.assign(_host, 'demo-host');

    final actor = repository.resolveActor(_host.concertId, _host.actorId);
    expect(actor.role, TicketRole.organizer);
    expect(actor.canConfirmOnlineDeposit, isTrue);
  });

  test('교체하면 이전 주인의 권한은 사라지고 새 주인 한 명만 남는다', () {
    repository.assign(_host, 'demo-member-a');

    final result = repository.assign(_host, 'demo-member-b');

    expect(result.owner?.id, 'demo-member-b');
    expect(
      repository.resolveActor(_host.concertId, 'demo-member-a').isAccountOwner,
      isFalse,
    );
    final actor = repository.resolveActor(_host.concertId, 'demo-member-b');
    expect(actor.role, TicketRole.member);
    expect(actor.canConfirmOnlineDeposit, isTrue);
    expect(actor.canManageAccountOwner, isFalse);
  });

  test('해제는 담당자와 그 사람의 온라인 입금 권한을 함께 없앤다', () {
    repository.assign(_host, 'demo-member-a');

    final result = repository.revoke(_host);

    expect(result.owner, isNull);
    expect(
      repository
          .resolveActor(_member.concertId, _member.actorId)
          .canConfirmOnlineDeposit,
      isFalse,
    );
  });

  for (final actorId in ['demo-member-a', 'demo-member-b', 'demo-guest']) {
    test('$actorId는 직접 저장소를 호출해도 지정과 해제가 거부된다', () {
      repository.assign(_host, 'demo-member-a');
      final scope = (concertId: ticketPreviewConcertId, actorId: actorId);
      final forbidden = isA<TicketAccountOwnerException>().having(
        (error) => error.reason,
        'reason',
        TicketAccountOwnerFailure.forbidden,
      );

      expect(
        () => repository.assign(scope, 'demo-member-b'),
        throwsA(forbidden),
      );
      expect(() => repository.revoke(scope), throwsA(forbidden));

      expect(repository.read(_host).owner?.id, 'demo-member-a');
    });
  }

  test('지원하지 않는 공연의 읽기 지정 해제는 거부되고 기존 공연은 유지된다', () {
    const other = (concertId: 'demo-concert-other', actorId: 'demo-host');
    repository.assign(_host, 'demo-member-a');
    final unsupported = isA<TicketAccountOwnerException>().having(
      (error) => error.reason,
      'reason',
      TicketAccountOwnerFailure.unknownConcert,
    );
    expect(repository.read(other).members, isEmpty);
    expect(repository.read(other).owner, isNull);
    expect(repository.read(other).actor.role, TicketRole.outsider);
    expect(
      () => repository.assign(other, 'demo-member-b'),
      throwsA(unsupported),
    );
    expect(() => repository.revoke(other), throwsA(unsupported));
    expect(repository.read(_host).owner?.id, 'demo-member-a');
    expect(
      repository.resolveActor(other.concertId, 'demo-member-a').isAccountOwner,
      isFalse,
    );
    expect(
      repository
          .resolveActor(other.concertId, 'demo-member-b')
          .canConfirmOnlineDeposit,
      isFalse,
    );
  });

  test('알 수 없는 선택지는 기존 담당자를 바꾸지 않는다', () {
    repository.assign(_host, 'demo-member-a');

    expect(
      () => repository.assign(_host, 'unknown-fixture'),
      throwsA(
        isA<TicketAccountOwnerException>().having(
          (error) => error.reason,
          'reason',
          TicketAccountOwnerFailure.unknownMember,
        ),
      ),
    );

    expect(repository.read(_host).owner?.id, 'demo-member-a');
  });

  test('알 수 없는 공연이나 행위자는 정보와 권한을 얻지 못한다', () {
    repository.assign(_host, 'demo-member-a');
    for (final scope in [
      (concertId: 'unknown-concert', actorId: 'demo-member-a'),
      (concertId: ticketPreviewConcertId, actorId: 'unknown-fixture'),
      (concertId: ticketPreviewConcertId, actorId: 'demo-guest'),
    ]) {
      final result = repository.read(scope);
      expect(result.members, isEmpty);
      expect(result.owner, isNull);
      expect(result.actor.role, TicketRole.outsider);
      expect(result.actor.canConfirmOnlineDeposit, isFalse);
    }
    expect(
      () => repository.assign((
        concertId: 'unknown-concert',
        actorId: 'demo-host',
      ), 'demo-member-a'),
      throwsA(
        isA<TicketAccountOwnerException>().having(
          (error) => error.reason,
          'reason',
          TicketAccountOwnerFailure.unknownConcert,
        ),
      ),
    );
  });

  test('중복 지정과 중복 해제는 변경 알림을 반복하지 않는다', () async {
    final changed = <String>[];
    final subscription = repository.changes.listen(changed.add);
    addTearDown(subscription.cancel);

    repository.assign(_host, 'demo-member-a');
    repository.assign(_host, 'demo-member-a');
    repository.revoke(_host);
    repository.revoke(_host);

    expect(changed, [ticketPreviewConcertId, ticketPreviewConcertId]);
  });
}
