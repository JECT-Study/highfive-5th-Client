import '../../models/withdrawal_check.dart';
import 'account_repository.dart';

/// dev `--dart-define=MOCK_ACCOUNT=<이름>`으로 고르는 탈퇴 확인 결과.
enum DevAccountScenario {
  /// 팀원이 있는 밴드의 대표자 → 위임 제한 팝업.
  blocked,

  /// 나 혼자인 밴드의 대표자 → 확인 팝업에 함께 삭제되는 밴드.
  solo,

  /// 대표자인 밴드 없음 → 기본 확인 팝업.
  member,

  /// 확인은 실제 서버(내 밴드·밴드 프로필)로 하고 탈퇴만 흉내 낸다.
  live,
}

/// 탈퇴 API가 없어 흐름(팝업 → 탈퇴 → 로그인 화면)을 dev에서 끝까지 볼 때 쓴다.
///
/// 탈퇴는 서버에 보내지 않고 성공으로 본다. 앱은 로그아웃되지만 서버 계정은 그대로라,
/// 같은 계정으로 다시 로그인하면 이전 계정으로 들어간다.
class DevMockAccountRepository implements AccountRepository {
  DevMockAccountRepository(this.scenario, this._live);

  final DevAccountScenario scenario;

  /// [DevAccountScenario.live]에서 확인을 맡기는 실제 저장소.
  final AccountRepository _live;

  static const _delay = Duration(milliseconds: 400);

  static const _teamBand = (id: 990201, name: '소음공장', teammateCount: 3);
  static const _soloBand = (id: 990202, name: '롹롹', teammateCount: 0);

  @override
  Future<WithdrawalCheck> checkWithdrawal() async {
    if (scenario == DevAccountScenario.live) return _live.checkWithdrawal();
    await Future<void>.delayed(_delay);
    return switch (scenario) {
      DevAccountScenario.blocked => const WithdrawalCheck(
        blockingBands: [_teamBand],
        deletedBands: [_soloBand],
      ),
      DevAccountScenario.solo => const WithdrawalCheck(
        deletedBands: [_soloBand],
      ),
      DevAccountScenario.member ||
      DevAccountScenario.live => const WithdrawalCheck(),
    };
  }

  @override
  Future<void> withdraw() => Future<void>.delayed(_delay);
}
