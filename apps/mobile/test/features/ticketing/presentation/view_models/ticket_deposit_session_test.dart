import 'package:flutter_test/flutter_test.dart';

import '../../roster_fixture.dart';

import 'package:highfive/features/ticketing/data/repositories/fixture_ticket_roster_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_page_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_settings_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_deposit_confirmation.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_scope.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_preview_session.dart';

TicketPreviewSession _session({LocalTicketAccountOwnerRepository? authority}) {
  final pages = PreviewTicketPageRepository();
  final owners = authority ?? LocalTicketAccountOwnerRepository();
  final roster = FixtureTicketRosterRepository(
    owners,
    isCurrent: (_) => true,
    now: () => DateTime(2026, 11, 28),
  );
  addTearDown(pages.dispose);
  addTearDown(owners.dispose);
  addTearDown(roster.dispose);
  final session = TicketPreviewSession(
    pages,
    TicketSettingsStore((
      concertId: ticketPreviewConcertId,
      actorId: ticketPreviewActorId,
      role: TicketRole.organizer,
    )),
    owners,
    TicketSalesRepository(now: () => DateTime(2026, 11, 28)),
    roster,
    now: () => DateTime(2026, 11, 28),
  );
  session.bindRoute(() => true); // 이 단위 fixture의 명시적 방문.
  session.selectActor('demo-host');
  session.settings.save(rosterSettingsDraft());
  session.selectActor('demo-guest');
  return session;
}

Matcher get _denied => throwsA(
  isA<TicketDepositFailure>().having(
    (error) => error.reason,
    'reason',
    TicketDepositFailureReason.denied,
  ),
);

void main() {
  for (final entry in [false, true]) {
    for (final restore in [false, true]) {
      test('직접 조회 중 권한 변경은 이전 응답을 폐기한다: 입장=$entry, 복원=$restore', () async {
        final authority = LocalTicketAccountOwnerRepository();
        final session = _session(authority: authority);
        addTearDown(session.dispose);
        session.bindRoute(() => true); // 이 단위 fixture의 명시적 방문.
        session.selectActor('demo-host');
        final host = session.scope;
        session.accountOwners.assign(host, 'demo-member-b');
        session.selectActor('demo-member-b');
        final scope = session.scope;
        final access = session.roster;
        final pending = entry
            ? access.loadEntryPreview(scope)
            : access.load(scope);
        authority.revoke(host);
        if (restore) authority.assign(host, 'demo-member-b');
        await expectLater(
          pending,
          entry ? _denied : throwsA(isA<TicketRosterFailure>()),
        );
        final current = await access.load(scope);
        expect(current, hasLength(restore ? 11 : 5));
        if (restore) {
          expect(current.every((row) => row.depositorLabel != null), isTrue);
        } else {
          expect(current.every((row) => row.bandId == 'demo-band-b'), isTrue);
          expect(current.every((row) => row.depositorLabel == null), isTrue);
        }
      });
    }
  }

  test('대표 지정 후 멤버 확인 결과가 대표 명단과 합계에 남고 해제는 즉시 적용된다', () async {
    final session = _session();
    addTearDown(session.dispose);
    session.bindRoute(() => true); // 이 단위 fixture의 명시적 방문.
    session.selectActor('demo-host');
    final hostScope = session.scope;
    session.accountOwners.assign(hostScope, 'demo-member-a');
    final store = session.roster;

    session.selectActor('demo-member-a');
    final memberScope = session.scope;
    final memberAccess = session.roster;
    await memberAccess.confirmDeposit(memberScope, 'demo-application-02');
    session.bindRoute(() => true); // 이 단위 fixture의 명시적 방문.
    session.selectActor('demo-host');
    final rows = await session.roster.load(session.scope);

    expect(session.roster, isNot(same(store)));
    expect(
      rows.singleWhere((row) => row.id == 'demo-application-02').status,
      TicketApplicationStatus.confirmed,
    );
    expect(
      rows
          .where(
            (row) =>
                row.status == TicketApplicationStatus.confirmed ||
                row.status == TicketApplicationStatus.entered,
          )
          .fold<int>(0, (total, row) => total + row.depositedAmount),
      135000,
    );

    // 화면 갱신을 기다리지 않고, 이전 actor의 보관된 명령부터 거부해야 한다.
    await expectLater(
      memberAccess.confirmDeposit(memberScope, 'demo-application-12'),
      _denied,
    );
    session.accountOwners.revoke(hostScope);
    session.selectActor('demo-member-a');
    await expectLater(
      session.roster.confirmDeposit(memberScope, 'demo-application-12'),
      _denied,
    );
    session.bindRoute(() => true); // 이 단위 fixture의 명시적 방문.
    session.selectActor('demo-host');
    expect(
      (await session.roster.load(hostScope))
          .singleWhere((row) => row.id == 'demo-application-12')
          .status,
      TicketApplicationStatus.pending,
    );
  });

  test('행위자 변경 직후 이전 대표의 보관된 조회와 쓰기는 repaint 전에 거부된다', () async {
    final session = _session();
    addTearDown(session.dispose);
    session.bindRoute(() => true); // 이 단위 fixture의 명시적 방문.
    session.selectActor('demo-host');
    final previous = session.scope;
    final store = session.roster;

    session.selectActor('demo-member-a');

    await expectLater(
      store.confirmDeposit(previous, 'demo-application-09'),
      _denied,
    );
    await expectLater(
      store.load(previous),
      throwsA(isA<TicketRosterFailure>()),
    );
    await session.roster.confirmDeposit(session.scope, 'demo-application-09');
    expect(
      (await session.roster.loadEntryPreview(session.scope))
          .singleWhere((row) => row.applicationId == 'demo-application-09')
          .qrEligible,
      isTrue,
    );
  });

  test('세션을 닫으면 보관한 저장소도 명령을 받지 않고 변경 스트림을 닫는다', () async {
    final session = _session();
    session.bindRoute(() => true); // 이 단위 fixture의 명시적 방문.
    session.selectActor('demo-host');
    final previous = session.scope;
    final store = session.roster;
    final closed = expectLater(store.changes, emitsDone);

    session.dispose();

    await closed;
    expect(() => session.roster, throwsA(isA<TicketPreviewAccessDenied>()));
    await expectLater(
      store.confirmDeposit(previous, 'demo-application-09'),
      _denied,
    );
  });

  test('현재 핸들도 다른 공연·행위자를 인자로 바꿔 명령할 수 없다', () async {
    final session = _session();
    addTearDown(session.dispose);
    session.bindRoute(() => true); // 이 단위 fixture의 명시적 방문.
    session.selectActor('demo-host');
    final access = session.roster;

    for (final requested in [
      (concertId: 'demo-concert', actorId: 'demo-member-a'),
      (concertId: 'demo-other', actorId: 'demo-host'),
    ]) {
      await expectLater(
        access.confirmDeposit(requested, 'demo-application-09'),
        _denied,
      );
      await expectLater(
        access.load(requested),
        throwsA(isA<TicketRosterFailure>()),
      );
    }
    expect(
      (await access.load(session.scope))
          .singleWhere((row) => row.id == 'demo-application-09')
          .status,
      TicketApplicationStatus.pending,
    );
  });
}
