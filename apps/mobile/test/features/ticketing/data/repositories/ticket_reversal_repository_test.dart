import 'package:flutter_test/flutter_test.dart';

import '../../roster_fixture.dart';

import 'package:highfive/features/ticketing/data/repositories/fixture_ticket_roster_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_roster_access.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_reversal.dart';
import 'package:highfive/features/ticketing/models/ticket_reversal_state.dart';

const _host = (concertId: 'demo-concert', actorId: 'demo-host');
const _memberA = (concertId: 'demo-concert', actorId: 'demo-member-a');
const _memberB = (concertId: 'demo-concert', actorId: 'demo-member-b');

void main() {
  late LocalTicketAccountOwnerRepository authority;
  late FixtureTicketRosterRepository repository;

  setUp(() {
    authority = LocalTicketAccountOwnerRepository();
    repository = rosterFixture(authority);
  });
  tearDown(() async {
    await repository.dispose();
    await authority.dispose();
  });

  for (final command in [
    (
      id: 'demo-application-11',
      action: TicketReversalAction.acceptCancellation,
    ),
    (id: 'demo-application-03', action: TicketReversalAction.returnToPending),
    (
      id: 'demo-application-01',
      action: TicketReversalAction.acceptCancellation,
    ),
    (id: 'demo-application-06', action: TicketReversalAction.recordRefund),
  ]) {
    test('성공한 ${command.action.name}만 행 이벤트 한 번을 내고 권한 이벤트를 내지 않는다', () async {
      authority.assign(_host, _host.actorId);
      final rows = <String>[];
      final permissions = <String>[];
      final rowSub = repository.rowChanges.listen(rows.add);
      final permissionSub = repository.changes.listen(permissions.add);
      addTearDown(rowSub.cancel);
      addTearDown(permissionSub.cancel);
      await repository.reverse(_host, command.id, command.action);
      expect(rows, ['demo-concert']);
      expect(permissions, isEmpty);
      final before = await repository.readReversalState(_host);
      await expectLater(
        repository.reverse(_host, command.id, command.action),
        throwsA(isA<TicketReversalFailure>()),
      );
      final after = await repository.readReversalState(_host);
      expect(rows, ['demo-concert']);
      expect(permissions, isEmpty);
      expect(after.consumedQuantity, before.consumedQuantity);
      expect(after.outbox, orderedEquals(before.outbox));
    });
  }

  test('조회 중 담당자가 해제됐다 같은 담당자로 돌아와도 이전 효과 snapshot을 반환하지 않는다', () async {
    authority.assign(_host, _host.actorId);
    final pending = repository.readReversalState(_host);
    authority.revoke(_host);
    authority.assign(_host, _host.actorId);
    await expectLater(pending, throwsA(isA<TicketReversalFailure>()));
    expect((await repository.readReversalState(_host)).outbox, isEmpty);
  });

  test('확인 복원은 수량을 한 번 되돌리고 새 입장 조회에서 QR 자격을 없앤다', () async {
    authority.assign(_host, _host.actorId);
    final before = await repository.readReversalState(_host);

    await repository.reverse(
      _host,
      'demo-application-03',
      TicketReversalAction.returnToPending,
    );

    final rows = await repository.load(_host);
    final row = rows.singleWhere((row) => row.id == 'demo-application-03');
    final entry = (await repository.loadEntryPreview(_host))
        .singleWhere((entry) => entry.applicationId == row.id);
    final after = await repository.readReversalState(_host);
    expect(row.status, TicketApplicationStatus.pending);
    expect(row.depositedAmount, 0);
    expect(entry.qrEligible, isFalse);
    expect(after.consumedQuantity, before.consumedQuantity - row.quantity);

    await expectLater(
      repository.reverse(_host, row.id, TicketReversalAction.returnToPending),
      throwsA(isA<TicketReversalFailure>()),
    );
    expect(
      (await repository.readReversalState(_host)).consumedQuantity,
      after.consumedQuantity,
    );

    await repository.confirmDeposit(_host, row.id);
    expect(
      (await repository.readReversalState(_host)).consumedQuantity,
      before.consumedQuantity,
    );
  });

  test('이미 반영한 취소는 응답 전 세대가 바뀌어도 성공 결과를 유지한다', () async {
    var current = true;
    final access = TicketRosterAccess(
      repository,
      scope: _host,
      isCurrent: () => current,
    );
    addTearDown(access.dispose);
    final command = access.reverse(
      _host,
      'demo-application-11',
      TicketReversalAction.acceptCancellation,
    );
    current = false;
    await expectLater(command, completes);
    final row = (await repository.load(_host))
        .singleWhere((row) => row.id == 'demo-application-11');
    expect(row.status, TicketApplicationStatus.cancelled);
    expect((await repository.readReversalState(_host)).outbox, hasLength(1));
    await expectLater(
      access.reverse(_host, row.id, TicketReversalAction.recordRefund),
      throwsA(isA<TicketReversalFailure>()),
    );
  });

  test('효과 조회는 동일 시점의 수량과 outbox snapshot을 반환한다', () async {
    final before = await repository.readReversalState(_host);
    final pending = repository.readReversalState(_host);
    await repository.reverse(
      _host,
      'demo-application-11',
      TicketReversalAction.acceptCancellation,
    );
    final snapshot = await pending;
    expect(snapshot.consumedQuantity, before.consumedQuantity);
    expect(snapshot.outbox, isEmpty);
    final after = await repository.readReversalState(_host);
    expect(after.consumedQuantity, before.consumedQuantity - 2);
    expect(after.outbox, hasLength(1));
  });

  test('대기 신청 취소는 수량을 바꾸지 않고 주최자와 현재 주인에게 알림 한 건을 보관한다', () async {
    authority.assign(_host, _memberA.actorId);
    final before = await repository.readReversalState(_host);
    final changes = <String>[];
    final authorityEvents = <String>[];
    final subscription = repository.rowChanges.listen(changes.add);
    final authoritySubscription = repository.changes.listen(
      authorityEvents.add,
    );
    addTearDown(subscription.cancel);
    addTearDown(authoritySubscription.cancel);

    await repository.reverse(
      _host,
      'demo-application-01',
      TicketReversalAction.acceptCancellation,
    );
    await expectLater(
      repository.reverse(
        _host,
        'demo-application-01',
        TicketReversalAction.acceptCancellation,
      ),
      throwsA(isA<TicketReversalFailure>()),
    );

    final after = await repository.readReversalState(_host);
    expect(after.consumedQuantity, before.consumedQuantity);
    expect(after.outbox, hasLength(1));
    expect(after.outbox.single.applicationId, 'demo-application-01');
    expect(after.outbox.single.recipientIds, {_host.actorId, _memberA.actorId});
    expect((await repository.readReversalState(_memberB)).outbox, isEmpty);
    expect(changes, ['demo-concert']);
    expect(authorityEvents, isEmpty);
  });

  test('입금된 취소 요청은 환불 필요를 거쳐 완료하고 수량은 취소 때만 복구한다', () async {
    authority.assign(_host, _memberA.actorId);
    final before = await repository.readReversalState(_host);

    await repository.reverse(
      _host,
      'demo-application-11',
      TicketReversalAction.acceptCancellation,
    );
    var row = (await repository.load(_host))
        .singleWhere((row) => row.id == 'demo-application-11');
    final cancelled = await repository.readReversalState(_host);
    expect(row.status, TicketApplicationStatus.cancelled);
    expect(row.cancellation, TicketCancellationStatus.refundRequired);
    expect(cancelled.consumedQuantity, before.consumedQuantity - row.quantity);
    expect(
      (await repository.loadEntryPreview(_host))
          .singleWhere((entry) => entry.applicationId == row.id)
          .qrEligible,
      isFalse,
    );

    await repository.reverse(
      _memberA,
      row.id,
      TicketReversalAction.recordRefund,
    );
    row = (await repository.load(_host))
        .singleWhere((row) => row.id == 'demo-application-11');
    expect(row.cancellation, TicketCancellationStatus.completed);
    expect(row.depositedAmount, 30000);
    expect(
      (await repository.readReversalState(_host)).consumedQuantity,
      cancelled.consumedQuantity,
    );
    expect((await repository.readReversalState(_host)).outbox, hasLength(1));
  });

  test('일부 입장한 행은 어떤 취소 명령도 수량과 알림을 바꾸지 못한다', () async {
    authority.assign(_host, _host.actorId);
    final before = await repository.readReversalState(_host);

    for (final action in TicketReversalAction.values) {
      await expectLater(
        repository.reverse(_host, 'demo-application-05', action),
        throwsA(isA<TicketReversalFailure>()),
      );
    }

    final after = await repository.readReversalState(_host);
    expect(after.consumedQuantity, before.consumedQuantity);
    expect(after.outbox, isEmpty);
  });

  test('A가 확인한 현장 09는 B가 복원할 수 없고 A가 복원하면 QR 자격을 없앤다', () async {
    await repository.confirmDeposit(_memberA, 'demo-application-09');
    final before = (await repository.load(_host))
        .singleWhere((row) => row.id == 'demo-application-09');
    await expectLater(
      repository.reverse(
        _memberB,
        'demo-application-09',
        TicketReversalAction.returnToPending,
      ),
      throwsA(
        isA<TicketReversalFailure>().having(
          (failure) => failure.reason,
          'reason',
          TicketReversalFailureReason.denied,
        ),
      ),
    );
    final denied = (await repository.load(_host))
        .singleWhere((row) => row.id == before.id);
    expect(
      (
        denied.status,
        denied.cancellation,
        denied.depositedAmount,
        denied.quantity,
        denied.enteredCount,
      ),
      (
        before.status,
        before.cancellation,
        before.depositedAmount,
        before.quantity,
        before.enteredCount,
      ),
    );

    await repository.reverse(
      _memberA,
      'demo-application-09',
      TicketReversalAction.returnToPending,
    );
    expect(
      (await repository.load(_memberA))
          .singleWhere((row) => row.id == 'demo-application-09')
          .status,
      TicketApplicationStatus.pending,
    );
    expect(
      (await repository.loadEntryPreview(_memberA))
          .singleWhere((row) => row.applicationId == before.id)
          .qrEligible,
      isFalse,
    );
  });

  test('명단 조회 후 계좌 담당이 해제되어도 명령 경계에서 현재 권한을 다시 검사한다', () async {
    authority.assign(_host, _memberA.actorId);
    await repository.load(_memberA);
    authority.revoke(_host);

    await expectLater(
      repository.reverse(
        _memberA,
        'demo-application-03',
        TicketReversalAction.returnToPending,
      ),
      throwsA(isA<TicketReversalFailure>()),
    );
    expect(
      (await repository.load(_host))
          .singleWhere((row) => row.id == 'demo-application-03')
          .status,
      TicketApplicationStatus.confirmed,
    );
  });

  test('입금 미확인과 이미 취소 완료 상태를 환불 기록으로 덮어쓰지 않는다', () async {
    authority.assign(_host, _host.actorId);

    for (final id in ['demo-application-07', 'demo-application-08']) {
      await expectLater(
        repository.reverse(_host, id, TicketReversalAction.recordRefund),
        throwsA(isA<TicketReversalFailure>()),
      );
    }
  });

  test('다른 공연과 외부인은 원본 행 식별자를 알아도 명령을 실행하지 못한다', () async {
    for (final scope in [
      (concertId: 'demo-concert-other', actorId: 'demo-host'),
      (concertId: 'demo-concert', actorId: 'demo-guest'),
    ]) {
      await expectLater(
        repository.reverse(
          scope,
          'demo-application-03',
          TicketReversalAction.returnToPending,
        ),
        throwsA(
          isA<TicketReversalFailure>().having(
            (failure) => failure.reason,
            'reason',
            TicketReversalFailureReason.denied,
          ),
        ),
      );
    }
  });

  test('다음 프레임 전에도 이전 행위자 핸들의 취소 명령은 현재 스코프 검사로 거절된다', () async {
    var selected = _host;
    final scoped = rosterFixture(
      authority,
      isCurrent: (scope) => scope == selected,
    );
    addTearDown(scoped.dispose);
    authority.assign(_host, _host.actorId);
    await scoped.load(_host);

    selected = _memberB;

    await expectLater(
      scoped.reverse(
        _host,
        'demo-application-03',
        TicketReversalAction.returnToPending,
      ),
      throwsA(
        isA<TicketReversalFailure>().having(
          (failure) => failure.reason,
          'reason',
          TicketReversalFailureReason.denied,
        ),
      ),
    );
    selected = _host;
    expect(
      (await scoped.load(_host))
          .singleWhere((row) => row.id == 'demo-application-03')
          .status,
      TicketApplicationStatus.confirmed,
    );
    expect((await scoped.readReversalState(_host)).outbox, isEmpty);
  });
}
