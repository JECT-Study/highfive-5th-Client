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

  /// 혼자인 밴드의 공연이 끝나지 않았고 환불이 남았다 → 탈퇴할 수 없다는 팝업 (닫기만).
  concert,

  /// 확인은 실제 서버(`GET /users/me/withdrawal-check`)로 하고 탈퇴만 흉내 낸다.
  live,
}

/// 실제 계정을 지우지 않고 팝업(위임 제한·공연 제한·확인) → 탈퇴 → 로그인 화면을 dev에서 볼 때 쓴다.
///
/// 탈퇴는 서버에 보내지 않고 성공으로 본다. 앱은 로그아웃되지만 서버 계정은 그대로라,
/// 같은 계정으로 다시 로그인하면 이전 계정으로 들어간다.
class DevMockAccountRepository implements AccountRepository {
  DevMockAccountRepository(this.scenario, this._live);

  final DevAccountScenario scenario;

  /// [DevAccountScenario.live]에서 확인을 맡기는 실제 저장소.
  final AccountRepository _live;

  static const _delay = Duration(milliseconds: 400);

  static const _soloBand = (id: 990202, name: '롹롹');
  static const _leaderBlocker = (
    type: WithdrawalBlockerType.leaderHasMembers,
    bandId: 990201,
    bandName: '소음공장',
    memberCount: 3,
    concertTitle: null,
  );
  static const _concertBlocker = (
    type: WithdrawalBlockerType.concertNotEnded,
    bandId: 990202,
    bandName: '롹롹',
    memberCount: 1,
    concertTitle: '겨울 합동공연',
  );
  static const _refundBlocker = (
    type: WithdrawalBlockerType.refundPending,
    bandId: 990202,
    bandName: '롹롹',
    memberCount: 1,
    concertTitle: '가을 합동공연',
  );

  @override
  Future<WithdrawalCheck> checkWithdrawal() async {
    if (scenario == DevAccountScenario.live) return _live.checkWithdrawal();
    await Future<void>.delayed(_delay);
    return switch (scenario) {
      DevAccountScenario.blocked => const WithdrawalCheck(
        blockers: [_leaderBlocker],
        deletedBands: [_soloBand],
      ),
      DevAccountScenario.concert => const WithdrawalCheck(
        blockers: [_concertBlocker, _refundBlocker],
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
