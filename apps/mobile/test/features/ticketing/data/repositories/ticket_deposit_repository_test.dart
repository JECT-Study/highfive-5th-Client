import 'package:flutter_test/flutter_test.dart';

import '../../roster_fixture.dart';

import 'package:highfive/features/ticketing/data/repositories/fixture_ticket_roster_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_deposit_confirmation.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_scope.dart';

const _host = (concertId: 'demo-concert', actorId: 'demo-host');
const _memberA = (concertId: 'demo-concert', actorId: 'demo-member-a');
const _memberB = (concertId: 'demo-concert', actorId: 'demo-member-b');
String _id(String suffix) => 'demo-application-$suffix';

Matcher _failure(TicketDepositFailureReason reason) => throwsA(
  isA<TicketDepositFailure>().having((e) => e.reason, 'reason', reason),
);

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

  test('현재 계좌 주인의 단건 온라인 확인은 같은 명단과 QR 자격에 반영된다', () async {
    authority.assign(_host, _memberA.actorId);

    await repository.confirmDeposit(_memberA, _id('02'));

    final row = (await repository.load(_host))
        .singleWhere((row) => row.id == _id('02'));
    expect(row.status, TicketApplicationStatus.confirmed);
    expect(row.depositedAmount, 30000);
    expect(row.enteredCount, 0);
    final entry = (await repository.loadEntryPreview(_host))
        .singleWhere((row) => row.applicationId == _id('02'));
    expect(entry.qrEligible, isTrue);
    expect(entry.remainingCount, 2);
  });

  test('참여 멤버는 자기 밴드의 현장 대기 신청을 확인한다', () async {
    await repository.confirmDeposit(_memberA, _id('09'));

    final row = (await repository.load(_memberA))
        .singleWhere((row) => row.id == _id('09'));
    expect(row.channel, TicketApplicationChannel.onSite);
    expect(row.status, TicketApplicationStatus.confirmed);
    expect(row.depositorLabel, isNull);
  });

  test('주최자라는 이유만으로 계좌 주인 권한을 대신하지 않는다', () async {
    await expectLater(
      repository.confirmDeposit(_host, _id('02')),
      _failure(TicketDepositFailureReason.denied),
    );

    expect(
      (await repository.load(_host))
          .singleWhere((row) => row.id == _id('02'))
          .status,
      TicketApplicationStatus.pending,
    );
  });

  test('다른 밴드의 현장 신청은 참여 멤버도 확인할 수 없다', () async {
    await expectLater(
      repository.confirmDeposit(_memberB, _id('09')),
      _failure(TicketDepositFailureReason.denied),
    );
  });

  test('다중 팀 멤버의 조회와 쓰기는 같은 행 범위와 입금자 마스킹을 쓴다', () async {
    final rows = await repository.load(_memberA);
    expect(
      rows.map((row) => row.id),
      unorderedEquals(
        [
          '01',
          '02',
          '03',
          '04',
          '05',
          '06',
          '07',
          '08',
          '09',
          '12',
          '11',
        ].map(_id),
      ),
    );
    expect(rows.every((row) => row.depositorLabel == null), isTrue);
    final memberB = await repository.load(_memberB);
    expect(
      memberB.map((row) => row.id),
      unorderedEquals(['02', '04', '06', '08', '12'].map(_id)),
    );
    expect(memberB.every((row) => row.depositorLabel == null), isTrue);

    await expectLater(
      repository.confirmDeposits(_memberA, {_id('09'), _id('04')}),
      _failure(TicketDepositFailureReason.notPending),
    );
    expect(
      (await repository.load(_memberA))
          .singleWhere((row) => row.id == _id('09'))
          .status,
      TicketApplicationStatus.pending,
    );
  });

  test('계좌 주인 교체 뒤 이전 조회 결과로 실행해도 최신 권한으로 거부한다', () async {
    authority.assign(_host, _memberA.actorId);
    await repository.load(_memberA);
    authority.assign(_host, _memberB.actorId);

    await expectLater(
      repository.confirmDeposit(_memberA, _id('02')),
      _failure(TicketDepositFailureReason.denied),
    );

    await repository.confirmDeposit(_memberB, _id('02'));
    expect(
      (await repository.load(_host))
          .singleWhere((row) => row.id == _id('02'))
          .status,
      TicketApplicationStatus.confirmed,
    );
  });

  test('두 온라인 신청의 일괄 확인은 변경 이벤트 한 번에 모두 보인다', () async {
    authority.assign(_host, _host.actorId);
    final snapshots = <Future<List<TicketApplicant>>>[];
    final subscription = repository.rowChanges.listen((_) {
      snapshots.add(repository.load(_host));
    });
    addTearDown(subscription.cancel);

    await repository.confirmDeposits(_host, {_id('02'), _id('12')});

    expect(snapshots, hasLength(1));
    final snapshot = await snapshots.single;
    expect(
      snapshot
          .where((row) => {_id('02'), _id('12')}.contains(row.id))
          .map((row) => row.status),
      [TicketApplicationStatus.confirmed, TicketApplicationStatus.confirmed],
    );
  });

  for (final invalid in [
    ('01', TicketDepositFailureReason.cancellationPending),
    ('03', TicketDepositFailureReason.notPending),
    ('missing', TicketDepositFailureReason.missing),
  ]) {
    test('일괄 선택의 ${invalid.$1}이 무효면 유효한 앞 행도 변경하지 않는다', () async {
      authority.assign(_host, _host.actorId);
      final changes = <String>[];
      final subscription = repository.rowChanges.listen(changes.add);
      addTearDown(subscription.cancel);

      await expectLater(
        repository.confirmDeposits(_host, {_id('02'), _id(invalid.$1)}),
        _failure(invalid.$2),
      );

      final row = (await repository.load(_host))
          .singleWhere((row) => row.id == _id('02'));
      expect(row.status, TicketApplicationStatus.pending);
      expect(row.depositedAmount, 0);
      expect(changes, isEmpty);
    });
  }

  test('확인했던 신청을 다시 확인하면 상태 재검사로 거부한다', () async {
    authority.assign(_host, _host.actorId);
    await repository.confirmDeposit(_host, _id('02'));

    await expectLater(
      repository.confirmDeposit(_host, _id('02')),
      _failure(TicketDepositFailureReason.notPending),
    );
  });

  test('현장 권한으로 온라인과 현장을 섞어 일괄 확인하면 모두 거부한다', () async {
    await expectLater(
      repository.confirmDeposits(_memberA, {_id('09'), _id('02')}),
      _failure(TicketDepositFailureReason.denied),
    );

    expect(
      (await repository.load(_memberA))
          .singleWhere((row) => row.id == _id('09'))
          .status,
      TicketApplicationStatus.pending,
    );
  });

  for (final scope in <TicketRosterScope>[
    (concertId: 'demo-concert', actorId: 'demo-guest'),
    (concertId: 'demo-concert-other', actorId: 'demo-host'),
    (concertId: 'demo-concert', actorId: '01012345678'),
  ]) {
    test('$scope은 명령 경계에서 거부된다', () async {
      await expectLater(
        repository.confirmDeposit(scope, _id('09')),
        _failure(TicketDepositFailureReason.denied),
      );
    });
  }

  test('취소와 대기는 QR 비활성이고 부분 입장은 잔여 인원만 제공한다', () async {
    final entries = await repository.loadEntryPreview(_host);

    expect(
      entries.where((row) => row.qrEligible).map((row) => row.applicationId),
      [_id('03'), _id('04'), _id('05')],
    );
    final partial = entries.singleWhere(
      (row) => row.applicationId == _id('05'),
    );
    expect(partial.bandId, 'demo-band-a');
    expect(partial.status, TicketApplicationStatus.entered);
    expect(partial.enteredCount, 1);
    expect(partial.remainingCount, 1);
    expect(
      (await repository.loadEntryPreview(_memberB))
          .map((row) => row.applicationId),
      unorderedEquals(['02', '04', '06', '08', '12'].map(_id)),
    );
  });
}
