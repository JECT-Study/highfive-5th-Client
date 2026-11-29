import 'package:flutter_test/flutter_test.dart';

import '../roster_fixture.dart';

import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_filter.dart';

void main() {
  test('상태·현장·입장 필터는 각각의 명단 의미를 독립적으로 적용한다', () async {
    final authority = LocalTicketAccountOwnerRepository();
    addTearDown(authority.dispose);
    final repository = rosterFixture(authority);
    addTearDown(repository.dispose);
    final rows = await repository.load((
      concertId: 'demo-concert',
      actorId: 'demo-host',
    ));
    final expected = {
      TicketRosterFilter.all: [
        '01',
        '02',
        '03',
        '04',
        '05',
        '06',
        '07',
        '08',
        '09',
        '12',
        '11',
      ],
      TicketRosterFilter.pending: ['01', '02', '09', '12'],
      TicketRosterFilter.confirmed: ['03', '04', '11'],
      TicketRosterFilter.onSite: ['04', '08', '09'],
      TicketRosterFilter.entered: ['05'],
      TicketRosterFilter.cancelled: ['06', '07', '08'],
    };

    for (final entry in expected.entries) {
      final result = rows.where(TicketRosterQuery(filter: entry.key).matches);
      expect(
        result.map((row) => row.id),
        entry.value.map((suffix) => 'demo-application-$suffix'),
        reason: entry.key.name,
      );
    }
  });

  test('초대 밴드·상태·공개 신청자 검색은 교집합으로 적용한다', () async {
    final authority = LocalTicketAccountOwnerRepository();
    addTearDown(authority.dispose);
    final repository = rosterFixture(authority);
    addTearDown(repository.dispose);
    final rows = await repository.load((
      concertId: 'demo-concert',
      actorId: 'demo-host',
    ));
    const query = TicketRosterQuery(
      filter: TicketRosterFilter.cancelled,
      bandId: 'demo-band-b',
      text: '  관객 08  ',
    );

    expect(rows.where(query.matches).map((row) => row.id), [
      'demo-application-08',
    ]);
  });
}
