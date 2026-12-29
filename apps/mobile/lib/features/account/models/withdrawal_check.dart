import 'package:json_annotation/json_annotation.dart';

/// 탈퇴하면 함께 삭제되는 밴드 (다른 팀원이 없는 내 밴드).
typedef WithdrawalBand = ({int id, String name});

/// 탈퇴를 막는 이유 (`GET /users/me/withdrawal-check`의 `blockers[].type`).
enum WithdrawalBlockerType {
  /// 다른 팀원이 있는 밴드의 대표자. 먼저 위임해야 한다.
  @JsonValue('LEADER_HAS_MEMBERS')
  leaderHasMembers,

  /// 혼자인 밴드가 주최·참여한 공연이 끝나지 않았다 (날짜 미정 포함).
  @JsonValue('CONCERT_NOT_ENDED')
  concertNotEnded,

  /// 혼자인 밴드가 주최한 공연에 환불·입금 확인이 필요한 취소 신청이 남았다.
  @JsonValue('REFUND_PENDING')
  refundPending,

  /// 앱이 모르는 이유. 서버가 막았으니 막는다.
  unknown,
}

/// 탈퇴를 막는 항목 하나. 공연 이유가 아니면 [concertTitle]은 null.
/// [memberCount]는 그 밴드의 현재 팀원 수(대표자 포함). 서버가 주지 않으면 null.
typedef WithdrawalBlocker = ({
  WithdrawalBlockerType type,
  int bandId,
  String bandName,
  int? memberCount,
  String? concertTitle,
});

/// 탈퇴하기를 눌렀을 때 서버가 알려 준 결과. 화면은 이것으로 어느 팝업을 띄울지 고른다.
///
/// 표시용이다. 탈퇴할 때 서버가 같은 조건을 다시 확인한다 (`USER_006`).
class WithdrawalCheck {
  const WithdrawalCheck({
    this.blockers = const [],
    this.deletedBands = const [],
  });

  /// 탈퇴를 막는 항목. 하나라도 있으면 탈퇴할 수 없다.
  final List<WithdrawalBlocker> blockers;

  /// 탈퇴하면 함께 삭제되는 밴드.
  final List<WithdrawalBand> deletedBands;

  bool get blocked => blockers.isNotEmpty;

  /// 먼저 위임해야 하는 밴드의 막는 항목.
  List<WithdrawalBlocker> get leaderBlockers => [
    for (final blocker in blockers)
      if (blocker.type == WithdrawalBlockerType.leaderHasMembers) blocker,
  ];
}
