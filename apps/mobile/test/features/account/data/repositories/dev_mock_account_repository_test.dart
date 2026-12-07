import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/account/data/repositories/account_repository.dart';
import 'package:highfive/features/account/data/repositories/dev_mock_account_repository.dart';
import 'package:highfive/features/account/models/withdrawal_check.dart';

/// live 경우에서 확인을 맡긴 횟수를 센다. 탈퇴는 불리면 안 된다.
class _LiveRepository implements AccountRepository {
  int checkCalls = 0;

  @override
  Future<WithdrawalCheck> checkWithdrawal() async {
    checkCalls++;
    return const WithdrawalCheck(deletedBands: [(id: 7, name: 'live')]);
  }

  @override
  Future<void> withdraw() async => fail('실제 탈퇴를 부르면 안 된다');
}

void main() {
  Future<WithdrawalCheck> check(
    DevAccountScenario scenario, [
    _LiveRepository? live,
  ]) => DevMockAccountRepository(
    scenario,
    live ?? _LiveRepository(),
  ).checkWithdrawal();

  test('blocked는 위임이 필요한 밴드를 준다', () async {
    final result = await check(DevAccountScenario.blocked);

    expect(result.blocked, isTrue);
    expect(result.leaderBlockers, hasLength(1));
  });

  test('concert는 위임 없이 공연·환불 이유로 막는다', () async {
    final result = await check(DevAccountScenario.concert);

    expect(result.blocked, isTrue);
    expect(result.leaderBlockers, isEmpty);
    expect(result.blockers.map((blocker) => blocker.type), [
      WithdrawalBlockerType.concertNotEnded,
      WithdrawalBlockerType.refundPending,
    ]);
  });

  test('solo는 막히지 않고 함께 삭제되는 밴드를 준다', () async {
    final result = await check(DevAccountScenario.solo);

    expect(result.blocked, isFalse);
    expect(result.deletedBands, hasLength(1));
  });

  test('member는 대표자인 밴드가 없다', () async {
    final result = await check(DevAccountScenario.member);

    expect(result.blocked, isFalse);
    expect(result.deletedBands, isEmpty);
  });

  test('live는 확인을 실제 저장소에 맡긴다', () async {
    final live = _LiveRepository();

    final result = await check(DevAccountScenario.live, live);

    expect(live.checkCalls, 1);
    expect(result.deletedBands.single.name, 'live');
  });

  test('탈퇴는 서버에 보내지 않고 성공한다', () async {
    for (final scenario in DevAccountScenario.values) {
      await expectLater(
        DevMockAccountRepository(scenario, _LiveRepository()).withdraw(),
        completes,
        reason: scenario.name,
      );
    }
  });
}
