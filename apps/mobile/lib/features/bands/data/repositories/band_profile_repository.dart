import '../../models/band_profile.dart';
import '../../models/band_profile_form.dart';

/// 홈 초대 카드에 필요한 코드와 실제로 합류한 팀원 수.
typedef BandInvite = ({String code, int memberCount});

/// 밴드 프로필을 읽고 고치며(팀원 누구나), 대표자는 팀원을 관리한다(위임·내보내기). 실패는 `BandFailure`로 던진다 (`network`·`unknown`…, docs/api/band-profile.md).
///
/// 앱은 `RemoteBandProfileRepository`, 테스트는 `FakeBandProfileRepository`를 쓴다.
abstract interface class BandProfileRepository {
  /// 읽기만 한다. 없는 밴드(해체·잘못된 주소)는 오류가 아니라 null이다. 화면은 '찾을 수 없음'을 보인다.
  /// 내 밴드인지·합류 코드는 서버가 판단해 담아 준다.
  Future<BandProfile?> fetchProfile(int bandId);

  /// 대표자를 팀원 [userId]에게 넘기고 바뀐 프로필을 돌려준다. 되돌릴 수 없다.
  Future<BandProfile> delegateLeader(int bandId, int userId);

  /// 팀원 [userId]를 내보내고 바뀐 프로필을 돌려준다. 대표자만 할 수 있다.
  Future<BandProfile> removeMember(int bandId, int userId);

  /// 현재 계정이 팀원인 밴드 목록 (마이페이지 `내 밴드`). 없으면 빈 목록이다.
  Future<List<MyBand>> fetchMyBands();

  /// 팀원에게만 제공하는 초대 정보. 팀이 없거나 초대 권한이 없으면 null이다.
  Future<BandInvite?> fetchInvite(int bandId);

  /// 수정 화면을 채울 현재 값 (코드). 없는 밴드이거나 팀원이 아니면 null이다.
  Future<BandProfileForm?> fetchForm(int bandId);

  /// [form] 전체를 저장한다. 저장했으면 true, 그사이 밴드가 없어졌거나 팀원이 아니게 됐으면 false다.
  /// 권한은 서버가 최종 판단한다.
  Future<bool> updateProfile(int bandId, BandProfileForm form);
}
