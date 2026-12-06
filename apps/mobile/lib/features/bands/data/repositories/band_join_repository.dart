import '../../models/joined_band.dart';

/// 방 코드로 밴드에 합류한다. 실패는 `BandFailure`로 던진다
/// (`inviteNotFound`·`alreadyMember`·`network`…, docs/api/band-join.md).
///
/// 서버에 코드로 밴드를 찾는 API가 없어 합류 전에 밴드를 미리 보여 주지 않는다.
abstract interface class BandJoinRepository {
  /// 팀원으로 등록한다. [inviteCode]는 영문 대문자+숫자 4자리로 맞춰서 넘긴다.
  Future<JoinedBand> join(String inviteCode);
}
