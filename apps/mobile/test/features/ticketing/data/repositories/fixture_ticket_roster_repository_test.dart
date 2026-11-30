import 'package:flutter_test/flutter_test.dart';

import '../../roster_fixture.dart';

import 'package:highfive/features/ticketing/data/repositories/fixture_ticket_roster_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_filter.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_scope.dart';

const _host = (concertId: 'demo-concert', actorId: 'demo-host');
const _memberA = (concertId: 'demo-concert', actorId: 'demo-member-a');
const _memberB = (concertId: 'demo-concert', actorId: 'demo-member-b');

void main() {
  late LocalTicketAccountOwnerRepository authority;
  late FixtureTicketRosterRepository repository;

  setUp(() {
    authority = LocalTicketAccountOwnerRepository();
    repository = rosterFixture(authority);
  });
  tearDown(() async {
    await repository.dispose();
    await authority.dispose();
  });

  test('외부인·다른 공연·실제 계정 형태 입력은 명단을 조회하지 못한다', () async {
    for (final scope in <TicketRosterScope>[
      (concertId: 'demo-concert', actorId: 'demo-guest'),
      (concertId: 'unknown-concert', actorId: 'demo-host'),
      (concertId: 'demo-concert-other', actorId: 'demo-host'),
      (concertId: 'demo-concert', actorId: '01012345678'),
    ]) {
      await expectLater(
        repository.load(scope),
        throwsA(
          isA<TicketRosterFailure>().having(
            (failure) => failure.reason,
            'reason',
            TicketRosterFailureReason.denied,
          ),
        ),
      );
    }
  });

  test('주최자도 현재 계좌 주인이 아니면 입금자 표기와 검색 결과가 없다', () async {
    authority.assign(_host, _memberA.actorId);

    final rows = await repository.load(_host);

    expect(rows, hasLength(11));
    expect(rows.every((row) => row.depositorLabel == null), isTrue);
    expect(rows.where(const TicketRosterQuery(text: '입금 03').matches), isEmpty);
  });

  test('담당자 교체는 다음 조회의 입금자 노출과 명단 범위에 즉시 반영된다', () async {
    authority.assign(_host, _memberA.actorId);
    final before = await repository.load(_memberA);
    expect(before, hasLength(11));
    expect(
      before
          .where(const TicketRosterQuery(text: '입금 03').matches)
          .map((row) => row.id),
      ['demo-application-03'],
    );

    authority.assign(_host, _memberB.actorId);
    final previousOwner = await repository.load(_memberA);
    final currentOwner = await repository.load(_memberB);

    expect(previousOwner.map((row) => row.id), [
      'demo-application-01',
      'demo-application-02',
      'demo-application-03',
      'demo-application-04',
      'demo-application-05',
      'demo-application-06',
      'demo-application-07',
      'demo-application-08',
      'demo-application-09',
      'demo-application-12',
      'demo-application-11',
    ]);
    expect(previousOwner.every((row) => row.depositorLabel == null), isTrue);
    expect(currentOwner, hasLength(11));
    expect(currentOwner.every((row) => row.depositorLabel != null), isTrue);
  });

  test('계좌 담당 해제 후에는 이전 담당자에게 검색 가능한 입금자가 남지 않는다', () async {
    authority.assign(_host, _memberB.actorId);
    await repository.load(_memberB);

    authority.revoke(_host);
    final rows = await repository.load(_memberB);

    expect(rows.map((row) => row.id), [
      'demo-application-02',
      'demo-application-04',
      'demo-application-06',
      'demo-application-08',
      'demo-application-12',
    ]);
    for (final query in ['입금', '입금 04', '입금 04**']) {
      expect(rows.where(TicketRosterQuery(text: query).matches), isEmpty);
    }
  });
}
