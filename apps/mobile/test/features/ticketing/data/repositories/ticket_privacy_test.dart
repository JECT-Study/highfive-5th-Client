import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_account_owner_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_settings_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_preview_session_provider.dart';
import 'package:highfive/features/ticketing/models/ticket_team_totals.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_roster_providers.dart';
import 'package:highfive/features/ticketing/data/repositories/fixture_ticket_roster_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_roster_access.dart';
import 'package:highfive/features/ticketing/models/ticket_deposit_confirmation.dart';
import 'package:highfive/features/ticketing/models/ticket_refund_detail.dart';
import 'package:highfive/features/ticketing/models/ticket_reversal.dart';
import 'package:highfive/features/ticketing/models/ticket_reversal_state.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_filter.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_scope.dart';

import '../../roster_fixture.dart';

const _host = (concertId: 'demo-concert', actorId: 'demo-host');
const _member = (concertId: 'demo-concert', actorId: 'demo-member-b');
const _refundId = 'demo-application-06';

void main() {
  late LocalTicketAccountOwnerRepository authority;
  late FixtureTicketRosterRepository repository;
  late MutableTicketSchedule schedule;
  late DateTime now;

  setUp(() {
    now = DateTime(2027, 1, 12, 20);
    schedule = MutableTicketSchedule();
    authority = LocalTicketAccountOwnerRepository()
      ..assign(_host, _host.actorId);
    repository = FixtureTicketRosterRepository(
      authority,
      isCurrent: (_) => true,
      schedule: schedule,
      now: () => now,
    );
  });
  tearDown(() async {
    await repository.dispose();
    await authority.dispose();
  });

  test('일정이 없으면 거절하고 저장 일정이 생긴 뒤에만 합성 명단을 연다', () async {
    schedule.available = false;
    await expectLater(
      repository.load(_host),
      throwsA(isA<TicketRosterFailure>()),
    );
    expect(repository.isExpired, isFalse);
    schedule.available = true;
    expect(await repository.load(_host), hasLength(11));
  });

  test('환불 상세는 현재 지정 주인의 미입장 환불 대상만 명시적으로 연다', () async {
    authority.assign(_host, _member.actorId);
    for (final scope in [
      _host,
      (concertId: 'other', actorId: _member.actorId),
    ]) {
      expect(
        () => openFixtureRefund(repository, scope, _refundId),
        throwsA(isA<TicketRosterFailure>()),
      );
    }
    for (final id in ['01', '03', '05', '07', '08']) {
      expect(
        () => openFixtureRefund(repository, _member, 'demo-application-$id'),
        throwsA(isA<TicketRosterFailure>()),
      );
    }
    expect(
      openFixtureRefund(repository, _member, _refundId).placeholder,
      TicketRefundPlaceholder.opaque,
    );
  });

  test('닫기와 새 열기는 이전 상세 핸들을 영구 무효화한다', () {
    final old = openFixtureRefund(repository, _host, _refundId);
    repository.closeRefund();
    final current = openFixtureRefund(repository, _host, _refundId);
    expect(old.placeholder, isNull);
    expect(current.placeholder, TicketRefundPlaceholder.opaque);
    final next = openFixtureRefund(repository, _host, _refundId);
    expect(current.placeholder, isNull);
    expect(next.placeholder, TicketRefundPlaceholder.opaque);
  });

  test('권한을 잃었다 되찾아도 이전 명단과 환불 상세는 되살아나지 않는다', () async {
    final rows = await repository.load(_host);
    final detail = openFixtureRefund(repository, _host, _refundId);
    authority.revoke(_host);
    authority.assign(_host, _host.actorId);
    expect(rows.every((row) => !row.isReadable), isTrue);
    expect(rows.where(const TicketRosterQuery().matches), isEmpty);
    expect(rows.every((row) => row.depositorLabel == null), isTrue);
    expect(detail.placeholder, isNull);
    expect(
      (await repository.load(_host)).every((row) => row.isReadable),
      isTrue,
    );
  });

  test('공연 종료는 반환된 명단·검색·입장 인계·상세를 폐기하고 집계만 남긴다', () async {
    final rows = await repository.load(_host);
    final entries = await repository.loadEntryPreview(_host);
    final detail = openFixtureRefund(repository, _host, _refundId);
    await repository.reverse(
      _host,
      'demo-application-11',
      TicketReversalAction.acceptCancellation,
    );
    expect((await repository.readReversalState(_host)).outbox, hasLength(1));
    now = schedule.end;
    expect(repository.refreshLifetime(), isFalse);
    expect(
      rows.every(
        (row) =>
            row.maskedLabel.isEmpty &&
            row.phoneSuffix.isEmpty &&
            row.depositorLabel == null,
      ),
      isTrue,
    );
    expect(rows.where(const TicketRosterQuery().matches), isEmpty);
    expect(
      entries.every((entry) => !entry.qrEligible && entry.remainingCount == 0),
      isTrue,
    );
    expect(detail.placeholder, isNull);
    await expectLater(
      repository.load(_host),
      throwsA(
        isA<TicketRosterFailure>()
            .having(
              (e) => e.reason,
              'reason',
              TicketRosterFailureReason.expired,
            )
            .having((e) => e.totals?.amount, 'amount', 75000)
            .having((e) => e.totals?.entered, 'entered', 1),
      ),
    );
    now = DateTime(2026, 11, 28);
    schedule.end = DateTime(2028);
    expect(repository.refreshLifetime(), isFalse);
    await expectLater(
      repository.readReversalState(_host),
      throwsA(isA<TicketReversalFailure>()),
    );
    await expectLater(
      repository.confirmDeposit(_host, 'demo-application-02'),
      throwsA(isA<TicketDepositFailure>()),
    );
    await expectLater(
      repository.reverse(_host, _refundId, TicketReversalAction.recordRefund),
      throwsA(isA<TicketReversalFailure>()),
    );
  });

  for (final entry in [false, true]) {
    test('종료 직전 시작한 entry=$entry 응답도 식별 정보를 복원하지 않는다', () async {
      final access = TicketRosterAccess(
        repository,
        scope: _host,
        isVisitCurrent: () => true,
        isCurrent: () => true,
      );
      addTearDown(access.dispose);
      final pending = entry
          ? access.loadEntryPreview(_host)
          : access.load(_host);
      now = schedule.end;
      await expectLater(
        pending,
        throwsA(anyOf(isA<TicketRosterFailure>(), isA<TicketDepositFailure>())),
      );
    });
  }

  test('방문 폐기는 다음 프레임 전 투영·상세·명령과 지연 응답을 닫는다', () async {
    var current = true;
    final access = TicketRosterAccess(
      repository,
      scope: _host,
      isVisitCurrent: () => true,
      isCurrent: () => current,
    );
    final rows = await access.load(_host);
    final detail = access.openRefund(_host, _refundId);
    final pending = access.load(_host);
    current = false;
    final disposed = access.dispose();
    expect(rows.every((row) => !row.isReadable), isTrue);
    expect(detail.placeholder, isNull);
    await expectLater(pending, throwsA(isA<TicketRosterFailure>()));
    await expectLater(
      access.confirmDeposit(_host, 'demo-application-02'),
      throwsA(isA<TicketDepositFailure>()),
    );
    await disposed;
    current = true;
    expect(rows.every((row) => !row.isReadable), isTrue);
  });

  test('같은 ID의 역할 상실도 이전 접근 핸들을 즉시 영구 폐기한다', () async {
    final actors = ValueNotifier<TicketPageScope>((
      concertId: _host.concertId,
      actorId: _host.actorId,
      role: TicketRole.organizer,
    ));
    final container = ProviderContainer(
      overrides: [
        ticketRosterStoreProvider.overrideWithValue(repository),
        ticketRosterActorScopeProvider.overrideWithValue(actors),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(actors.dispose);
    final access = container.read(ticketRosterAccessProvider)!;
    final rows = await access.load(_host);
    final detailAccess = TicketRosterAccess(
      repository,
      scope: _host,
      isCurrent: access.isCurrent,
      isVisitCurrent: () => true,
    );
    addTearDown(detailAccess.dispose);
    final detail = detailAccess.openRefund(_host, _refundId);
    actors.value = (
      concertId: _host.concertId,
      actorId: _host.actorId,
      role: TicketRole.outsider,
    );
    expect(rows.every((row) => !row.isReadable), isTrue);
    expect(detail.placeholder, isNull);
    actors.value = (
      concertId: _host.concertId,
      actorId: _host.actorId,
      role: TicketRole.organizer,
    );
    await expectLater(access.load(_host), throwsA(isA<TicketRosterFailure>()));
    await expectLater(
      access.reverse(_host, _refundId, TicketReversalAction.recordRefund),
      throwsA(isA<TicketReversalFailure>()),
    );
    expect(rows.every((row) => !row.isReadable), isTrue);
  });

  test('종료 후 담당 해제는 비식별 집계도 현재 팀 범위로 제한한다', () async {
    authority.assign(_host, _member.actorId);
    now = schedule.end;
    repository.refreshLifetime();
    await expectLater(
      repository.load(_member),
      throwsA(
        isA<TicketRosterFailure>().having(
          (e) => e.totals?.amount,
          'owner total',
          105000,
        ),
      ),
    );
    authority.revoke(_host);
    await expectLater(
      repository.load(_member),
      throwsA(
        isA<TicketRosterFailure>().having(
          (e) => e.totals?.amount,
          'member total',
          15000,
        ),
      ),
    );
  });

  test('방문이 없는 루트와 처음부터 외부인인 같은 ID에는 환불을 발급하지 않는다', () {
    final root = ProviderContainer(
      overrides: [ticketRosterStoreProvider.overrideWithValue(repository)],
    );
    addTearDown(root.dispose);
    expect(
      () => root
          .read(ticketRefundRepositoryProvider)
          .openRefund(_host, _refundId),
      throwsA(isA<TicketRosterFailure>()),
    );
    final actors = ValueNotifier<TicketPageScope>((
      concertId: _host.concertId,
      actorId: _host.actorId,
      role: TicketRole.outsider,
    ));
    addTearDown(actors.dispose);
    final scoped = ProviderContainer(
      overrides: [
        ticketRosterStoreProvider.overrideWithValue(repository),
        ticketRosterActorScopeProvider.overrideWithValue(actors),
      ],
    );
    addTearDown(scoped.dispose);
    expect(
      () => scoped
          .read(ticketRefundRepositoryProvider)
          .openRefund(_host, _refundId),
      throwsA(isA<TicketRosterFailure>()),
    );
  });

  test('종료 오류도 응답 전 담당 해제 뒤에는 과거 전체 집계를 반환하지 않는다', () async {
    authority.assign(_host, _member.actorId);
    now = schedule.end;
    repository.refreshLifetime();
    final access = TicketRosterAccess(
      repository,
      scope: _member,
      isVisitCurrent: () => true,
      isCurrent: () => true,
    );
    addTearDown(access.dispose);
    final pending = access.load(_member);
    authority.revoke(_host);
    await expectLater(
      pending,
      throwsA(
        isA<TicketRosterFailure>()
            .having((e) => e.reason, 'reason', TicketRosterFailureReason.denied)
            .having((e) => e.totals, 'totals', isNull),
      ),
    );
  });

  test('권한이 회수된 이전 행에서는 팀별 집계를 다시 만들지 않는다', () async {
    final oldRows = await repository.load(_host);
    authority.revoke(_host);
    expect(TicketTeamTotals.fromRows(oldRows).amount, 0);
    expect(TicketTeamTotals.fromRows(oldRows).teams, isEmpty);
    expect(
      TicketTeamTotals.fromRows(await repository.load(_host)).amount,
      105000,
    );
  });

  test('거부된 열기와 이전 접근의 dispose는 현재 상세를 닫지 않는다', () async {
    final old = TicketRosterAccess(
      repository,
      scope: _host,
      isVisitCurrent: () => true,
      isCurrent: () => true,
    );
    old.openRefund(_host, _refundId);
    final current = TicketRosterAccess(
      repository,
      scope: _host,
      isVisitCurrent: () => true,
      isCurrent: () => true,
    );
    final detail = current.openRefund(_host, _refundId);
    await old.dispose();
    expect(detail.placeholder, TicketRefundPlaceholder.opaque);
    expect(
      () => openFixtureRefund(repository, _member, _refundId),
      throwsA(isA<TicketRosterFailure>()),
    );
    expect(detail.placeholder, TicketRefundPlaceholder.opaque);
    await current.dispose();
    expect(detail.placeholder, isNull);
  });

  test('담당자 알림 중 종료를 감지해도 중첩 add 없이 폐기를 알린다', () async {
    final rows = await repository.load(_host);
    final events = <String>[];
    final subscription = repository.changes.listen((id) {
      events.add(id);
      repository.refreshLifetime();
    });
    addTearDown(subscription.cancel);
    now = schedule.end;
    authority.revoke(_host);
    await Future<void>.value();
    expect(events, ['demo-concert', 'demo-concert']);
    expect(rows.every((row) => !row.isReadable), isTrue);
  });

  test('원본 저장소와 경로 없는 루트 세션도 환불 상세 발급을 거부한다', () {
    expect(
      () => repository.openRefund(_host, _refundId),
      throwsA(isA<TicketRosterFailure>()),
    );
    final container = ProviderContainer(
      overrides: [
        ticketRosterStoreProvider.overrideWithValue(repository),
        ticketAccountOwnerRepositoryProvider.overrideWithValue(authority),
        ticketSettingsClockProvider.overrideWithValue(
          () => DateTime(2026, 11, 28),
        ),
      ],
    );
    addTearDown(container.dispose);
    final session = container.read(ticketPreviewSessionProvider)
      ..selectActor('demo-host');
    session.settings.save(rosterSettingsDraft());
    final access = session.roster;
    expect(
      () => access.openRefund(_host, _refundId),
      throwsA(isA<TicketRosterFailure>()),
    );
    session.bindRoute(() => true); // 단위 테스트의 명시적 합성 방문.
    final detail = access.openRefund(_host, _refundId);
    expect(detail.placeholder, TicketRefundPlaceholder.opaque);
    session.closeVisit();
    expect(detail.placeholder, isNull);
    expect(
      () => repository.openRefund(_host, _refundId),
      throwsA(isA<TicketRosterFailure>()),
    );
  });

  for (final expire in [false, true]) {
    test('표시 행의 모든 상태 복사도 원본과 같은 수명을 따른다: end=$expire', () async {
      final row = (await repository.load(_host)).first;
      final copies = [
        row.withConfirmedDeposit(),
        row.withApplicationState(
          status: row.status,
          cancellation: row.cancellation,
          depositedAmount: row.depositedAmount,
        ),
      ];
      expect(
        copies.every((copy) => copy.isReadable && copy.maskedLabel.isNotEmpty),
        isTrue,
      );
      if (expire) {
        now = schedule.end;
        repository.refreshLifetime();
      } else {
        authority.revoke(_host);
      }
      copies.add(row.withConfirmedDeposit());
      expect(
        copies.every(
          (copy) =>
              !copy.isReadable &&
              copy.maskedLabel.isEmpty &&
              copy.phoneSuffix.isEmpty &&
              copy.depositorLabel == null,
        ),
        isTrue,
      );
      expect(TicketTeamTotals.fromRows(copies).amount, 0);
    });
  }

  test('루트 만료 오류의 전체 집계도 반환 전에 최신 담당 범위로 바뀐다', () async {
    authority.assign(_host, _member.actorId);
    now = schedule.end;
    repository.refreshLifetime();
    final pending = repository.load(_member);
    authority.revoke(_host);
    await expectLater(
      pending,
      throwsA(
        isA<TicketRosterFailure>().having(
          (e) => e.totals?.amount,
          'current member amount',
          15000,
        ),
      ),
    );
  });

  test('한 접근에서 A 다음 B를 열어도 A의 늦은 닫기는 B를 건드리지 않는다', () async {
    final access = TicketRosterAccess(
      repository,
      scope: _host,
      isVisitCurrent: () => true,
      isCurrent: () => true,
    );
    addTearDown(access.dispose);
    final a = access.openRefund(_host, _refundId);
    final b = access.openRefund(_host, _refundId);
    access.closeRefund(a);
    expect(a.placeholder, isNull);
    expect(b.placeholder, TicketRefundPlaceholder.opaque);
    access.closeRefund(b);
    expect(b.placeholder, isNull);
  });

  test('다른 actor scope의 늦은 폐기는 현재 상세 토큰에 영향을 주지 않는다', () async {
    final actors = ValueNotifier<TicketPageScope>((
      concertId: _host.concertId,
      actorId: _host.actorId,
      role: TicketRole.organizer,
    ));
    addTearDown(actors.dispose);
    final container = ProviderContainer(
      overrides: [
        ticketRosterStoreProvider.overrideWithValue(repository),
        ticketRosterActorScopeProvider.overrideWithValue(actors),
      ],
    );
    final base = container.read(ticketRosterAccessProvider)!;
    final first = TicketRosterAccess(
      repository,
      scope: _host,
      isCurrent: base.isCurrent,
      isVisitCurrent: () => true,
    );
    addTearDown(first.dispose);
    first.openRefund(_host, _refundId);
    final current = TicketRosterAccess(
      repository,
      scope: _host,
      isVisitCurrent: () => true,
      isCurrent: () => true,
    );
    addTearDown(current.dispose);
    final detail = current.openRefund(_host, _refundId);
    actors.value = (
      concertId: _host.concertId,
      actorId: _host.actorId,
      role: TicketRole.outsider,
    );
    expect(detail.placeholder, TicketRefundPlaceholder.opaque);
    container.dispose();
    expect(detail.placeholder, TicketRefundPlaceholder.opaque);
  });

  test('취소 조회의 마지막 await 사이에 시계만 종료선을 넘어도 알림 ID를 반환하지 않는다', () async {
    final store = _EndAfterReversalRead(
      authority,
      schedule: schedule,
      now: () => now,
      crossEnd: () => now = schedule.end,
    );
    addTearDown(store.dispose);
    await store.reverse(
      _host,
      'demo-application-11',
      TicketReversalAction.acceptCancellation,
    );
    final access = TicketRosterAccess(
      store,
      scope: _host,
      isVisitCurrent: () => true,
      isCurrent: () => true,
    );
    addTearDown(access.dispose);
    await expectLater(
      access.readReversalState(_host),
      throwsA(isA<TicketReversalFailure>()),
    );
  });

  testWidgets('종료 타이머는 읽기나 화면 조작 없이 폐기 이벤트를 보낸다', (tester) async {
    final start = tester.binding.clock.now();
    schedule.end = start.add(const Duration(seconds: 1));
    final timerStore = FixtureTicketRosterRepository(
      authority,
      isCurrent: (_) => true,
      schedule: schedule,
      now: tester.binding.clock.now,
    );
    final events = <String>[];
    final subscription = timerStore.changes.listen(events.add);
    final rows = await timerStore.load(_host);
    // 대기 sleep이 아니라 제품의 종료 타이머 경계까지 가상 시간을 진행한다.
    await tester.pump(const Duration(seconds: 1));
    expect(events, ['demo-concert']);
    expect(rows.every((row) => !row.isReadable), isTrue);
    await tester.runAsync(() async {
      await subscription.cancel();
      await timerStore.dispose();
    });
  });
}

class _EndAfterReversalRead extends FixtureTicketRosterRepository {
  _EndAfterReversalRead(
    super.authority, {
    required super.schedule,
    required super.now,
    required this.crossEnd,
  }) : super(isCurrent: (_) => true);
  final void Function() crossEnd;
  @override
  Future<TicketReversalSnapshot> readReversalState(
    TicketRosterScope scope,
  ) async {
    final snapshot = await super.readReversalState(scope);
    crossEnd();
    return snapshot;
  }
}
