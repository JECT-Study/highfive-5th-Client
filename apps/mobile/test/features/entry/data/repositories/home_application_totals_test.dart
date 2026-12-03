import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/data/repositories/synthetic_entry_repository.dart';

void main() {
  test('신청 건수와 입금 대기는 티켓 인원과 구별하고 같은 접수 재시도는 한 건이다', () {
    final repository = SyntheticEntryRepository(
      clock: () => DateTime.utc(2026, 11, 28, 9, 30),
    );
    addTearDown(repository.dispose);
    final scope = repository.scope;
    expect(repository.applicationTotals(scope)!.applications, 3);
    expect(repository.applicationTotals(scope)!.pending, 1);
    final request = repository.openOnsiteApplication(scope)!;

    repository.createOnsiteApplication(request);
    repository.createOnsiteApplication(request);

    expect(repository.applicationTotals(scope)!.applications, 4);
    expect(repository.applicationTotals(scope)!.pending, 2);
    expect(repository.totals(scope)!.confirmed, 3);
    final review = repository.reviewSyntheticTransfer(scope, 'demo-onsite-1')!;
    repository.confirmOnsiteDeposit(review);
    repository.confirmOnsiteDeposit(review);
    expect(repository.applicationTotals(scope)!.applications, 4);
    expect(repository.applicationTotals(scope)!.pending, 1);
    expect(repository.totals(scope)!.confirmed, 5);
    expect(repository.totals(scope)!.entered, 0);
  });

  test('전체 현황 권한은 자기 밴드 입금 권한에서 추론하지 않으며 과거 범위는 폐기한다', () {
    final repository = SyntheticEntryRepository(
      clock: () => DateTime.utc(2026, 11, 28, 9, 30),
    );
    addTearDown(repository.dispose);
    final previous = repository.scope;
    final deposit = repository.activate('demo-concert', 'demo-deposit-only');
    expect(repository.applicationTotals(previous), isNull);
    expect(repository.applicationTotals(deposit), isNull);
    expect(repository.totals(deposit), isNull);
    expect(repository.onsiteApplications(deposit), isEmpty);
    repository.revokeOperator(deposit);
    expect(repository.onsiteApplications(deposit), isNull);
  });
}
