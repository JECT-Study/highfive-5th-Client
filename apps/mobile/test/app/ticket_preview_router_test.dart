import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/ticketing/models/ticket_application_page.dart';
import 'package:highfive/features/ticketing/models/ticket_account_owner.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_account_owner_providers.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/models/ticket_settings.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_page_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_settings_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_sales_view_model.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_page_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';

import '../features/ticketing/settings_fixture.dart';

class _SignedOutSession extends SessionViewModel {
  _SignedOutSession(this.value);

  final Session? value;

  @override
  Future<Session?> build() async => value;

  void change(Session? next) => state = AsyncData(next);
}

void main() {
  test('같은 세션에서는 생성 결과를 유지하고 전환·로그아웃 시 이전 저장소를 폐기한다', () async {
    final container = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(AppEnv.forFlavorName('dev')),
        sessionExpiryProvider.overrideWithValue(SessionExpiry()),
        ticketSettingsClockProvider.overrideWithValue(() => settingsNow),
        sessionProvider.overrideWith(() => _SignedOutSession(null)),
      ],
    );
    addTearDown(container.dispose);
    await container.read(sessionProvider.future);
    container.read(routerProvider);
    const host = (
      concertId: ticketPreviewConcertId,
      actorId: ticketPreviewActorId,
      role: TicketRole.organizer,
    );
    final session =
        container.read(sessionProvider.notifier) as _SignedOutSession;
    for (final next in [
      const Session(accessToken: 'fixture-a'),
      const Session(accessToken: 'fixture-b'),
      null,
    ]) {
      final old = container.read(ticketPageRepositoryProvider);
      final owners = container.read(ticketAccountOwnerRepositoryProvider);
      final organizer = (concertId: host.concertId, actorId: host.actorId);
      const memberId = 'demo-member-a';
      expect(owners.read(organizer).owner, isNull);
      owners.assign(organizer, memberId);
      expect(
        owners.resolveActor(host.concertId, memberId).canConfirmOnlineDeposit,
        isTrue,
      );
      final lease = ticketSettingsLeaseProvider((
        scope: host,
        actorScope: null,
        route: Object(),
      ));
      final subscription = container.listen(lease, (_, _) {});
      final settings = container.read(lease);
      settings.update(validTicketSettings());
      expect(settings.save(), isNotNull);
      final schedule = settings.scheduleSource;
      final savedSchedule = schedule.readSchedule()!;
      final sales = container.read(ticketSalesRepositoryProvider);
      expect(sales.read(host, savedSchedule), TicketSalesStatus.open);
      sales.change(host, savedSchedule, TicketSalesAction.close);
      expect(
        container.read(ticketSalesRepositoryProvider).read(host, savedSchedule),
        TicketSalesStatus.closed,
      );
      final created = await old.create(host);
      expect(
        await container.read(ticketPageRepositoryProvider).find(host),
        same(created),
      );
      session.change(next);
      final newOwners = container.read(ticketAccountOwnerRepositoryProvider);
      expect(newOwners.read(organizer).owner, isNull);
      expect(
        newOwners
            .resolveActor(host.concertId, memberId)
            .canConfirmOnlineDeposit,
        isFalse,
      );
      expect(
        owners.resolveActor(host.concertId, memberId).canConfirmOnlineDeposit,
        isFalse,
      );
      expect(
        () => owners.assign(organizer, memberId),
        throwsA(isA<TicketAccountOwnerException>()),
      );
      expect(container.read(ticketSalesRepositoryProvider), isNot(same(sales)));
      expect(
        () => sales.change(host, savedSchedule, TicketSalesAction.resume),
        throwsStateError,
      );
      expect(schedule.readSchedule, throwsA(isA<TicketSettingsFailure>()));
      expect(settings.canEdit, isFalse);
      expect(container.read(lease).scheduleSource.readSchedule(), isNull);
      subscription.close();
      expect(
        await container.read(ticketPageRepositoryProvider).find(host),
        isNull,
      );
      await expectLater(old.create(host), throwsA(isA<TicketPageFailure>()));
    }
  });
  for (final flavor in Flavor.values) {
    for (final signedIn in [false, true]) {
      testWidgets('${flavor.name}의 로그인 $signedIn 상태에서 dev 티켓 진입을 구분한다', (
        tester,
      ) async {
        final container = ProviderContainer(
          overrides: [
            sessionExpiryProvider.overrideWithValue(SessionExpiry()),
            appEnvProvider.overrideWithValue(AppEnv.forFlavorName(flavor.name)),
            sessionProvider.overrideWith(
              () => _SignedOutSession(
                signedIn ? const Session(accessToken: 'synthetic-token') : null,
              ),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container.read(sessionProvider.future);
        final router = container.read(routerProvider);
        router.go(AppRoutes.devTicketPage);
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
          expect(find.byType(TicketPageView), findsOneWidget);
          expect(find.byKey(TicketPageView.createKey), findsOneWidget);
        } else {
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
