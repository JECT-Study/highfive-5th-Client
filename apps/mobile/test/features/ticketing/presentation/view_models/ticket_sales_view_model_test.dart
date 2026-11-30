import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_settings_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/models/ticket_settings.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_sales_view_model.dart';

import '../../settings_fixture.dart';

void main() {
  for (final revokeLease in [false, true]) {
    test('현재 actor 또는 읽기 lease가 폐기되면 캐시된 판매 VM도 마감하지 않는다 $revokeLease', () {
      const host = (
        concertId: ticketPreviewConcertId,
        actorId: ticketPreviewActorId,
        role: TicketRole.organizer,
      );
      var actor = host;
      final now = DateTime(2026, 11, 28);
      final settings = TicketSettingsRepository(
        role: host.role,
        concert: TicketSettingsConcert.demo,
        actorId: host.actorId,
        now: () => now,
        currentScope: () => actor,
      );
      final saved = settings.save(validTicketSettings());
      final repository = TicketSalesRepository(now: () => now);
      final container = ProviderContainer(
        overrides: [
          ticketSalesRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final scope = (actor: host, source: settings);
      container.listen(ticketSalesProvider(scope), (_, _) {});
      final model = container.read(ticketSalesProvider(scope).notifier);
      expect(
        container.read(ticketSalesProvider(scope)),
        TicketSalesStatus.open,
      );

      if (revokeLease) {
        settings.close();
      } else {
        actor = (
          concertId: host.concertId,
          actorId: 'demo-member-a',
          role: TicketRole.member,
        );
      }
      model.change(TicketSalesAction.close);

      expect(model.canManage, isFalse);
      expect(repository.read(host, saved.schedule), TicketSalesStatus.open);
    });
  }
}
