import '../../models/band_invite.dart';

/// 방 코드로 밴드를 찾고 합류한다. 실패는 `BandFailure`로 던진다
/// (`inviteNotFound`·`alreadyMember`·`network`…, docs/api/band-join.md).
///
/// 서버에 API가 아직 없다. 지금은 `FakeBandJoinRepository`만 있고,
/// API가 생기면 실제 구현을 만들어 `app/di.dart`의 등록 한 줄만 바꾼다.
abstract interface class BandJoinRepository {
  /// 읽기만 한다. 없는 코드·이미 속한 밴드는 여기서 걸러 확인 시트를 열지 않는다.
  /// [inviteCode]는 영문 대문자+숫자 4자리로 맞춰서 넘긴다.
  Future<BandInvite> findByCode(String inviteCode);

  /// 팀원으로 등록한다. 조회 뒤 상황이 바뀔 수 있어 여기 결과가 최종 판단이다.
  Future<JoinedBand> join(String inviteCode);
}
