import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/fixture_ticket_roster_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_settings_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/models/ticket_settings.dart';

import '../../roster_fixture.dart';

void main() {
  testWidgets('첫 일정 저장은 명단 조회 없이도 저장된 종료 시각에 폐기를 알린다', (tester) async {
    const scope = (
      concertId: ticketPreviewConcertId,
      actorId: ticketPreviewActorId,
      role: TicketRole.organizer,
    );
    final authority = LocalTicketAccountOwnerRepository();
    final settingsStore = TicketSettingsStore(scope);
    final repository = FixtureTicketRosterRepository(
      authority,
      schedule: settingsStore,
      now: tester.binding.clock.now,
    );
    final settings = TicketSettingsRepository(
      role: TicketRole.organizer,
      concert: TicketSettingsConcert.demo,
      actorId: ticketPreviewActorId,
      now: tester.binding.clock.now,
      store: settingsStore,
    );
    final events = <String>[];
    final subscription = repository.changes.listen(events.add);
    final start = tester.binding.clock.now();
    final end = start.add(const Duration(minutes: 4));
    settings.save(
      rosterSettingsDraft().copyWith(
        performanceStartsAt: start.add(const Duration(minutes: 3)),
        performanceEndsAt: end,
        registrationClosesAt: start.add(const Duration(minutes: 1)),
        refundClosesAt: start.add(const Duration(minutes: 2)),
      ),
    );
    expect(events, isEmpty);
    // 제품의 예약 타이머 경계까지 가상 시간을 진행한다. 조회로 폐기를 유발하지 않는다.
    await tester.pump(end.difference(start));
    expect(events, [ticketPreviewConcertId]);
    expect(repository.isExpired, isTrue);
    await tester.runAsync(() async {
      await subscription.cancel();
      await repository.dispose();
      await settingsStore.dispose();
      await authority.dispose();
    });
  });
}
