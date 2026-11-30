import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_deposit_confirmation.dart';
import 'package:highfive/features/ticketing/models/ticket_reversal.dart';
import 'package:highfive/features/ticketing/models/ticket_reversal_state.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_scope.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_deposit_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_reversal_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_preview_session_provider.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_roster_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_settings_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_preview_session.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_roster_access.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';

import '../../roster_fixture.dart';

const _host = (concertId: 'demo-concert', actorId: 'demo-host');

Future<TicketRosterFailure> _expired(TicketRosterAccess access) async {
  try {
    await access.load(_host);
  } on TicketRosterFailure catch (error) {
    expect(error.reason, TicketRosterFailureReason.expired);
    return error;
  }
  throw TestFailure('종료된 명단이 반환됐다.');
}

void main() {
  late ProviderContainer root;
  late DateTime now;
  setUp(() {
    now = DateTime(2026, 11, 28);
    root = ProviderContainer(
      overrides: [ticketSettingsClockProvider.overrideWithValue(() => now)],
    );
  });
  tearDown(() => root.dispose());

  TicketPreviewSession start({bool save = true}) {
    final session = root.read(ticketPreviewSessionProvider)
      ..bindRoute(() => true)
      ..selectActor('demo-host');
    final access = session.roster; // 실제와 같이 저장 전 방문을 원본에 연결한다.
    expect(access.isValid, isTrue);
    if (save) session.settings.save(rosterSettingsDraft());
    session.accountOwners.assign(_host, _host.actorId);
    return session;
  }

  test('부모 런타임 핸들은 활성 자식 방문에서도 원본 권한을 얻지 않는다', () async {
    final parentQuery = root.read(ticketRosterRepositoryProvider);
    final parentDeposit = root.read(ticketDepositRepositoryProvider);
    final parentReversal = root.read(ticketReversalRepositoryProvider);
    final owner = root.read(ticketRosterStoreProvider);
    await expectLater(owner.load(_host), throwsA(isA<TicketRosterFailure>()));
    final first = start();
    final rows = await owner.load(_host);
    expect(rows.every((row) => row.isReadable), isTrue);
    await expectLater(
      parentQuery.load(_host),
      throwsA(isA<TicketRosterFailure>()),
    );
    await expectLater(
      parentDeposit.confirmDeposit(_host, 'demo-application-02'),
      throwsA(isA<TicketDepositFailure>()),
    );
    await expectLater(
      parentReversal.readReversalState(_host),
      throwsA(isA<TicketReversalFailure>()),
    );
    first.closeVisit();
    expect(rows.every((row) => !row.isReadable), isTrue);
    await expectLater(owner.load(_host), throwsA(isA<TicketRosterFailure>()));
    await expectLater(
      owner.confirmDeposit(_host, 'demo-application-02'),
      throwsA(isA<TicketDepositFailure>()),
    );
    await expectLater(
      owner.reverse(
        _host,
        'demo-application-03',
        TicketReversalAction.returnToPending,
      ),
      throwsA(isA<TicketReversalFailure>()),
    );
    root.invalidate(ticketPreviewSessionProvider);
    final second = start(save: false);
    expect(await second.roster.load(_host), isNotEmpty);
    expect(rows.every((row) => !row.isReadable), isTrue);
    await expectLater(
      parentQuery.load(_host),
      throwsA(isA<TicketRosterFailure>()),
    );
    await expectLater(
      parentDeposit.confirmDeposit(_host, 'demo-application-02'),
      throwsA(isA<TicketDepositFailure>()),
    );
  });

  for (final roleLoss in [false, true]) {
    test('보관한 만료 예외는 방문 폐기와 같은 행위자의 재방문을 따라가지 않는다: role=$roleLoss', () async {
      final first = start();
      final access = first.roster;
      now = first.operationalSchedule.performanceEndsAt;
      first.refreshLifetime();
      final old = await _expired(access);
      expect(old.totals?.amount, 105000);
      if (roleLoss) {
        first.selectActor('demo-guest');
      } else {
        first.closeVisit();
      }
      expect(old.totals, isNull);
      root.invalidate(ticketPreviewSessionProvider);
      final second = start(save: false);
      final fresh = await _expired(second.roster);
      expect(fresh.totals?.amount, 105000);
      expect(old.totals, isNull);
      second.closeVisit();
      expect(fresh.totals, isNull);
    });
  }

  test('행위자 알림만 있는 접근은 환불 방문으로 대체되지 않는다', () async {
    final owners = LocalTicketAccountOwnerRepository()
      ..assign(_host, _host.actorId);
    final fixture = rosterFixture(owners);
    final actors = ValueNotifier<TicketPageScope>((
      concertId: _host.concertId,
      actorId: _host.actorId,
      role: TicketRole.organizer,
    ));
    final container = ProviderContainer(
      overrides: [
        ticketRosterStoreProvider.overrideWithValue(fixture),
        ticketRosterActorScopeProvider.overrideWithValue(actors),
      ],
    );
    try {
      final access = container.read(ticketRosterAccessProvider)!;
      expect(
        await access.load(_host),
        isNotEmpty,
      ); // 합성 데이터 읽기 방문은 fixture가 명시했다.
      expect(
        () => access.openRefund(_host, 'demo-application-06'),
        throwsA(isA<TicketRosterFailure>()),
      );
    } finally {
      container.dispose();
      actors.dispose();
      await fixture.dispose();
      await owners.dispose();
    }
  });

  test('같은 scope라도 다른 방문 세대가 연결되면 예전 명령 핸들은 거부한다', () async {
    final owners = LocalTicketAccountOwnerRepository()
      ..assign(_host, _host.actorId);
    final fixture = rosterFixture(owners);
    final a = Object();
    fixture.useVisit(a, _host, () => true);
    final access = TicketRosterAccess(
      fixture,
      scope: _host,
      isCurrent: () => true,
      isVisitCurrent: () => true,
    );
    try {
      final rows = await access.load(_host);
      fixture.endVisit(a);
      fixture.useVisit(Object(), _host, () => true);
      expect(access.isValid, isFalse);
      expect(rows.every((row) => !row.isReadable), isTrue);
      await expectLater(
        access.confirmDeposit(_host, 'demo-application-02'),
        throwsA(isA<TicketDepositFailure>()),
      );
      expect(
        () => access.openRefund(_host, 'demo-application-06'),
        throwsA(isA<TicketRosterFailure>()),
      );
    } finally {
      await access.dispose();
      await fixture.dispose();
      await owners.dispose();
    }
  });
}
