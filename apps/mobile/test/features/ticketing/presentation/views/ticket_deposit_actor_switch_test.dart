import '../../roster_fixture.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/fixture_ticket_roster_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_page_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_settings_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/models/ticket_settings.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_preview_session_provider.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_account_owner_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_page_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_settings_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_roster_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_account_owner_view_model.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_deposit_view_model.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_page_view_model.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_sales_view_model.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_preview_session.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_roster_view_model.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_management_preview.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_roster_section.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_applicant_row.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_selection_controls.dart';

Future<void> _reveal(WidgetTester tester, Finder target) =>
    tester.scrollUntilVisible(
      target,
      300,
      scrollable: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );

void main() {
  for (final bulk in [false, true]) {
    for (final roundTrip in [false, true]) {
      testWidgets('역할 전환 roundTrip=$roundTrip에서 이전 bulk=$bulk 콜백은 쓰지 않는다', (
        tester,
      ) async {
        final pages = PreviewTicketPageRepository();
        addTearDown(pages.dispose);
        final owners = LocalTicketAccountOwnerRepository();
        addTearDown(owners.dispose);
        final store = FixtureTicketRosterRepository(
          owners,
          isCurrent: (_) => true,
          now: () => DateTime(2026, 11, 28),
        );
        const hostPageScope = (
          concertId: ticketPreviewConcertId,
          actorId: ticketPreviewActorId,
          role: TicketRole.organizer,
        );
        final settingsStore = TicketSettingsStore(hostPageScope);
        final sales = TicketSalesRepository(now: () => DateTime(2026, 11, 28));
        final prepared = TicketPreviewSession(
          pages,
          settingsStore,
          owners,
          sales,
          store,
          now: () => DateTime(2026, 11, 28),
        );
        addTearDown(prepared.dispose);
        prepared.selectActor('demo-host');
        final host = prepared.scope;
        prepared.settings.save(
          TicketSettingsDraft(
            price: '10000',
            capacity: '100',
            account: TicketDemoAccount.sample,
            contact: TicketDemoContact.sample,
            performanceStartsAt: DateTime(2027, 1, 12, 19),
            performanceEndsAt: DateTime(2027, 1, 12, 21),
            registrationClosesAt: DateTime(2027, 1, 12, 18),
            refundClosesAt: DateTime(2027, 1, 12, 17),
            refundPolicy: '합성 공연 환불 규정',
          ),
        );
        await prepared.pages.create(prepared.pageScope);
        prepared.accountOwners.assign(host, 'demo-member-a');
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              ticketPageRepositoryProvider.overrideWithValue(pages),
              ticketSettingsStoreProvider(hostPageScope)
                  .overrideWithValue(settingsStore),
              ticketAccountOwnerRepositoryProvider.overrideWithValue(owners),
              ticketSalesRepositoryProvider.overrideWithValue(sales),
              ticketRosterStoreProvider.overrideWith((ref) {
                ref.onDispose(store.dispose);
                return store;
              }),
              ticketSettingsClockProvider.overrideWithValue(
                () => DateTime(2026, 11, 28),
              ),
            ],
            child: Consumer(
              builder: (context, ref, child) {
                // 부모가 이미 같은 family를 읽었어도 child scope는 새 VM을 써야 한다.
                ref.watch(ticketPageViewModelProvider(hostPageScope));
                ref.watch(ticketAccountOwnerProvider(host));
                ref.watch(ticketRosterViewModelProvider(host));
                ref.watch(ticketDepositViewModelProvider(host));
                return MaterialApp(
                  theme: AppTheme.light,
                  home: const TicketManagementPreview(),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('ticketActor_demo-host')));
        await tester.pumpAndSettle();
        final session = ProviderScope.containerOf(
          tester.element(find.byKey(const ValueKey('ticketActor_demo-host'))),
        ).read(ticketPreviewSessionProvider);
        await _reveal(tester, find.byType(TicketRosterSection));
        final previousContainer = ProviderScope.containerOf(
          tester.element(find.byType(TicketRosterSection)),
        );
        expect(
          previousContainer.read(ticketRosterRepositoryProvider),
          same(session.roster),
        );
        final staleHostCommand = tester
            .widget<AppButton>(
              find.byKey(
                const ValueKey('ticketDeposit_confirm_demo-application-09'),
              ),
            )
            .onPressed!;
        tester
            .widget<AppCheckbox>(
              find.byKey(
                const ValueKey('ticketDeposit_select_demo-application-09'),
              ),
            )
            .onChanged!(true);
        await tester.pump();
        final staleBulkCommand = tester
            .widget<AppButton>(
              find.byKey(const ValueKey('ticketDeposit_confirmSelected')),
            )
            .onPressed!;

        await tester.tap(
          find.byKey(const ValueKey('ticketActor_demo-member-a')),
        );
        // 다음 프레임을 그리기 전에도 이전 투영과 쓰기 권한은 남지 않는다.
        expect(
          previousContainer.read(ticketRosterViewModelProvider(host)).value,
          isNull,
        );
        if (roundTrip) session.selectActor('demo-host');
        if (bulk) {
          staleBulkCommand();
        } else {
          staleHostCommand();
        }
        if (roundTrip) session.selectActor('demo-member-a');
        await tester.pumpAndSettle();
        expect(
          (await session.roster.load(session.scope))
              .singleWhere((row) => row.id == 'demo-application-09')
              .status,
          TicketApplicationStatus.pending,
        );
        await _reveal(tester, find.byType(TextField));
        await tester.enterText(find.byType(TextField), '관객 02');
        await tester.pumpAndSettle();
        final confirm = find.byKey(
          const ValueKey('ticketDeposit_confirm_demo-application-02'),
        );
        await tester.ensureVisible(confirm);
        await tester.tap(confirm);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('ticketActor_demo-host')));
        await tester.pumpAndSettle();
        await _reveal(tester, find.byType(TicketRosterSection));
        final currentContainer = ProviderScope.containerOf(
          tester.element(find.byType(TicketRosterSection)),
        );
        expect(
          currentContainer.read(ticketRosterRepositoryProvider),
          same(session.roster),
        );
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .controller
              .text,
          isEmpty,
        );
        final rows = await session.roster.load(host);
        expect(
          rows.singleWhere((row) => row.id == 'demo-application-02').status,
          TicketApplicationStatus.confirmed,
        );
        final rendered = tester.widget<TicketApplicantRow>(
          find.byWidgetPredicate(
            (widget) =>
                widget is TicketApplicantRow &&
                widget.applicant.id == 'demo-application-02',
          ),
        );
        expect(rendered.applicant.status, TicketApplicationStatus.confirmed);
        await closeRosterFixtures(tester);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
