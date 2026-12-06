/// 탈퇴 전에 살펴본, 내가 대표자인 밴드. [teammateCount]는 나를 뺀 팀원 수.
typedef WithdrawalBand = ({int id, String name, int teammateCount});

/// 탈퇴하기를 눌렀을 때 확인한 결과. 화면은 이것으로 어느 팝업을 띄울지 고른다.
///
/// 표시용이다. 대표자 제한·밴드 삭제의 최종 판단은 서버가 한다.
class WithdrawalCheck {
  const WithdrawalCheck({
    this.blockingBands = const [],
    this.deletedBands = const [],
  });

  /// 팀원이 있어 먼저 위임해야 하는 밴드. 하나라도 있으면 탈퇴할 수 없다.
  final List<WithdrawalBand> blockingBands;

  /// 나 혼자인 밴드. 탈퇴하면 같이 삭제된다.
  final List<WithdrawalBand> deletedBands;

  bool get blocked => blockingBands.isNotEmpty;
}
