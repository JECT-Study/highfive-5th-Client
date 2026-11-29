import '../features/ticketing/roster_fixture.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_preview_session_provider.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_settings_providers.dart';
import 'package:highfive/features/ticketing/models/ticket_settings.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_management_preview.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_page_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';

class _SignedOutSession extends SessionViewModel {
  _SignedOutSession(this.value);

  final Session? value;

  @override
  Future<Session?> build() async => value;
}

void main() {
  testWidgets('dev 경로를 나갔다 다시 들어와도 수동 마감과 담당자는 유지한다', (tester) async {
    final container = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(AppEnv.forFlavorName('dev')),
        sessionProvider.overrideWith(() => _SignedOutSession(null)),
        ticketSettingsClockProvider.overrideWithValue(
          () => DateTime(2026, 11, 28),
        ),
      ],
    );
    await container.read(sessionProvider.future);
    final router = container.read(routerProvider)..go(AppRoutes.devTicketPage);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    final previous = ProviderScope.containerOf(
      tester.element(find.byKey(const ValueKey('ticketActor_demo-host'))),
    ).read(ticketPreviewSessionProvider)..selectActor('demo-host');
    previous.settings.save(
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
    await previous.pages.create(previous.pageScope);
    previous.accountOwners.assign(previous.scope, 'demo-member-a');
    previous.sales.change(
      previous.pageScope,
      previous.operationalSchedule,
      TicketSalesAction.close,
    );
    await tester.pumpAndSettle();
    router.go(AppRoutes.login);
    await tester.pumpAndSettle();
    expect(find.byType(TicketManagementPreview), findsNothing);
    router.go(AppRoutes.devTicketPage);
    await tester.pumpAndSettle();
    final reopened = ProviderScope.containerOf(
      tester.element(find.byKey(const ValueKey('ticketActor_demo-host'))),
    ).read(ticketPreviewSessionProvider);
    expect(reopened, isNot(same(previous)));
    expect(reopened.actorId, 'demo-guest');
    await tester.tap(find.byKey(const ValueKey('ticketActor_demo-host')));
    await tester.pumpAndSettle();

    expect(find.byKey(TicketPageView.createdKey), findsOneWidget);
    expect(
      find.byKey(const ValueKey(TicketSalesStatus.closed)),
      findsOneWidget,
    );
    expect(
      reopened.accountOwners.read(reopened.scope).owner?.id,
      'demo-member-a',
    );
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });

  for (final flavor in Flavor.values) {
    for (final signedIn in [false, true]) {
      testWidgets('${flavor.name}의 로그인 $signedIn 상태에서 dev 티켓 진입을 구분한다', (
        tester,
      ) async {
        final container = ProviderContainer(
          overrides: [
            appEnvProvider.overrideWithValue(AppEnv.forFlavorName(flavor.name)),
            sessionProvider.overrideWith(
              () => _SignedOutSession(
                signedIn ? const Session(accessToken: 'synthetic-token') : null,
              ),
            ),
          ],
        );
        await container.read(sessionProvider.future);
        final router = container.read(routerProvider);
        router.go(
          '${AppRoutes.devTicketPage}?role=organizer&actorId=demo-host',
        );
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: AppTheme.light,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (flavor == Flavor.dev) {
          expect(find.byType(TicketManagementPreview), findsOneWidget);
          expect(
            container.read(ticketPreviewSessionProvider).actorId,
            'demo-guest',
          );
          expect(find.byType(TicketPageView), findsNothing);
          expect(find.byKey(TicketPageView.createKey), findsNothing);
          await tester.tap(find.byKey(const ValueKey('ticketActor_demo-host')));
          await tester.pumpAndSettle();
          expect(find.byType(TicketPageView), findsOneWidget);
          expect(find.byKey(TicketPageView.createKey), findsOneWidget);
        } else {
          expect(find.byType(TicketManagementPreview), findsNothing);
          expect(find.byType(TicketPageView), findsNothing);
          expect(find.byKey(TicketPageView.createKey), findsNothing);
        }
        // dev의 예외가 기존 홈·약관 인증 조건을 바꾸지 않는다.
        expect(
          sessionRedirect(const AsyncData(null), AppRoutes.home),
          AppRoutes.login,
        );
      });
    }
  }
}
