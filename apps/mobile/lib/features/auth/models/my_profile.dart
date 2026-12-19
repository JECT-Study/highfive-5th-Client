import 'package:freezed_annotation/freezed_annotation.dart';

part 'my_profile.freezed.dart';

/// 마이페이지 위쪽에 보이는 내 프로필 (`GET /api/v1/users/me`, docs/api/profile.md).
/// 장르·포지션은 코드가 아니라 화면에 보일 이름이다 (예: `록`, `베이스`).
@freezed
abstract class MyProfile with _$MyProfile {
  const factory MyProfile({
    required String nickname,

    /// 없으면 null (기본 이미지).
    String? profileImageUrl,

    /// 고른 순서대로. 직접입력은 사용자가 쓴 값이다.
    required List<String> genres,
    required List<String> positions,
  }) = _MyProfile;
}
