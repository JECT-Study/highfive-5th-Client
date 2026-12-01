import '../../roster_fixture.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_settings.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_preview_session_provider.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_roster_providers.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_scope.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_roster_view_model.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_management_preview.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_roster_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';

ProviderContainer _container(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byKey(const ValueKey('ticketAccess_body'))),
  listen: false,
);

void main() {
  testWidgets('실제 프리뷰의 생성 완료 명단은 행위자 전환 즉시 이전 검색과 투영을 버린다', (tester) async {
    final parent = ProviderContainer();
    const hostScope = (concertId: 'demo-concert', actorId: 'demo-host');
    parent.listen(ticketRosterViewModelProvider(hostScope), (_, _) {});
    final parentHandle = parent.read(
      ticketRosterViewModelProvider(hostScope).notifier,
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: parent,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TicketManagementPreview(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TicketRosterSection), findsNothing);

    await tester.tap(find.byKey(const ValueKey('ticketActor_demo-host')));
    await tester.pumpAndSettle();
    final hostContainer = _container(tester);
    final session = hostContainer.read(ticketPreviewSessionProvider);
    session.settings.save(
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
    await session.pages.create(session.pageScope);
    session.accountOwners.assign(session.scope, session.actorId);
    await tester.pumpAndSettle();
    expect(find.byType(TicketRosterSection), findsOneWidget);
    final hostProvider = ticketRosterViewModelProvider(session.scope);
    final oldScope = session.scope;
    final oldHandle = hostContainer.read(hostProvider.notifier);
    expect(oldHandle, isNot(same(parentHandle)));
    final oldRepository = hostContainer.read(ticketRosterRepositoryProvider);
    oldHandle.setSearch('입금 03');
    expect(hostContainer.read(hostProvider).value?.visible, hasLength(1));

    // 다음 프레임이나 ProviderScope dispose를 기다리지 않는 동기 상태 검사다.
    session.selectActor('demo-member-a');
    session.selectActor('demo-host');
    expect(hostContainer.read(hostProvider).value, isNull);
    await expectLater(
      oldRepository.load(oldScope),
      throwsA(isA<TicketRosterFailure>()),
    );
    session.selectActor('demo-member-b');
    expect(hostContainer.read(hostProvider).value, isNull);
    oldHandle.setSearch('입금 03');
    oldHandle.retry();
    expect(hostContainer.read(hostProvider).value, isNull);
    await expectLater(
      oldRepository.load(oldScope),
      throwsA(isA<TicketRosterFailure>()),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TicketRosterSection), findsOneWidget);
    final memberContainer = _container(tester);
    final memberProvider = ticketRosterViewModelProvider(session.scope);
    final memberState = memberContainer.read(memberProvider).requireValue;
    expect(memberState.query.text, isEmpty);
    expect(
      memberState.applicants.every((row) => row.depositorLabel == null),
      isTrue,
    );
    expect(
      memberState.applicants.every((row) => row.bandId == 'demo-band-b'),
      isTrue,
    );

    session.selectActor('demo-guest');
    expect(memberContainer.read(memberProvider).value, isNull);
    await tester.pumpAndSettle();
    expect(find.byType(TicketRosterSection), findsNothing);
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });
}
