import '../../models/band_profile.dart';
import '../../models/band_profile_form.dart';

/// 밴드 프로필을 읽고 고친다. 실패는 `BandFailure`로 던진다 (`network`·`unknown`…, docs/api/band-profile.md).
///
/// 서버에 API가 아직 없다. 지금은 `FakeBandProfileRepository`만 있고,
/// API가 생기면 실제 구현을 만들어 `app/di.dart`의 등록 한 줄만 바꾼다.
abstract interface class BandProfileRepository {
  /// 읽기만 한다. 없는 밴드(해체·잘못된 주소)는 오류가 아니라 null이다. 화면은 '찾을 수 없음'을 보인다.
  /// 내 밴드인지·합류 코드는 서버가 판단해 담아 준다.
  Future<BandProfile?> fetchProfile(int bandId);

  /// 현재 계정이 팀원인 밴드 목록 (마이페이지 `내 밴드`). 없으면 빈 목록이다.
  Future<List<MyBand>> fetchMyBands();

  /// 수정 화면을 채울 현재 값 (코드). 없는 밴드이거나 팀원이 아니면 null이다.
  Future<BandProfileForm?> fetchForm(int bandId);

  /// [form] 전체를 저장한다. 저장했으면 true, 그사이 밴드가 없어졌거나 팀원이 아니게 됐으면 false다.
  /// 권한·이름 중복은 서버가 최종 판단한다. 이름 중복은 `BandFailureReason.nameTaken`으로 던진다.
  Future<bool> updateProfile(int bandId, BandProfileForm form);
}
