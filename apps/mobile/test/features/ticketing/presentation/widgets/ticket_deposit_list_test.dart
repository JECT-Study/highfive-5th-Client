import '../../roster_fixture.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_scope.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_account_owner_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_deposit_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_roster_providers.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_roster_view.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_deposit_list.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_selection_controls.dart';

const _host = (concertId: 'demo-concert', actorId: 'demo-host');
const _member = (concertId: 'demo-concert', actorId: 'demo-member-a');
Finder _key(String suffix) => find.byKey(ValueKey('ticketDeposit_$suffix'));

Future<void> _pump(
  WidgetTester tester,
  ProviderContainer container,
  TicketRosterScope scope,
) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: TicketRosterView(scope: scope, embedded: true),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('계좌 주인 전체 선택은 유효 신청만 골라 같은 명단에 일괄 반영한다', (tester) async {
    final container = ProviderContainer(
      overrides: [...rosterFixtureOverrides()],
    );
    container
        .read(ticketAccountOwnerRepositoryProvider)
        .assign(_host, _host.actorId);
    await _pump(tester, container, _host);
    await tester.ensureVisible(_key('selectAll'));
    await tester.tap(_key('selectAll'));
    await tester.pumpAndSettle();

    final selected = tester
        .widgetList<AppCheckbox>(
          find.descendant(
            of: find.byType(TicketDepositList),
            matching: find.byType(AppCheckbox),
          ),
        )
        .where((checkbox) => checkbox.checked);
    expect(selected, hasLength(4)); // 전체 선택 + 온라인 2건 + 현장 1건
    expect(
      tester.widget<AppButton>(_key('confirm_demo-application-01')).onPressed,
      isNull,
    );

    await tester.ensureVisible(_key('confirmSelected'));
    await tester.tap(_key('confirmSelected'));
    await tester.pumpAndSettle();

    final rows = await container
        .read(ticketRosterRepositoryProvider)
        .load(_host);
    expect(
      {
        for (final row in rows)
          if ([
            '02',
            '09',
            '12',
          ].any((suffix) => row.id == 'demo-application-$suffix'))
            row.id: row.status,
      },
      {
        'demo-application-02': TicketApplicationStatus.confirmed,
        'demo-application-09': TicketApplicationStatus.confirmed,
        'demo-application-12': TicketApplicationStatus.confirmed,
      },
    );
    expect(
      rows.singleWhere((row) => row.id == 'demo-application-01').status,
      TicketApplicationStatus.pending,
    );
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('참여 멤버의 현장 단건 확인은 QR 자격을 활성화하지만 입장 수는 바꾸지 않는다', (tester) async {
    final container = ProviderContainer(
      overrides: [...rosterFixtureOverrides()],
    );
    await _pump(tester, container, _member);
    await tester.ensureVisible(_key('confirm_demo-application-09'));

    await tester.tap(_key('confirm_demo-application-09'));
    await tester.pumpAndSettle();

    final entries = await container
        .read(ticketDepositRepositoryProvider)
        .loadEntryPreview(_member);
    final row = entries.singleWhere(
      (row) => row.applicationId == 'demo-application-09',
    );
    expect(row.qrEligible, isTrue);
    expect(row.enteredCount, 0);
    expect(row.remainingCount, 2);
    await closeRosterFixtures(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('주최자도 계좌 미지정이면 온라인 확인 버튼이 비활성이다', (tester) async {
    final container = ProviderContainer(
      overrides: [...rosterFixtureOverrides()],
    );
    await _pump(tester, container, _host);

    expect(
      tester.widget<AppButton>(_key('confirm_demo-application-02')).onPressed,
      isNull,
    );
    expect(
      tester.widget<AppButton>(_key('confirm_demo-application-09')).onPressed,
      isNotNull,
    );
    await closeRosterFixtures(tester);
  });
}
