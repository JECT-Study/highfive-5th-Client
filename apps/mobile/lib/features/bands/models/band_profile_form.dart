import 'package:freezed_annotation/freezed_annotation.dart';

import 'band_profile.dart';

part 'band_profile_form.freezed.dart';

/// 밴드 프로필 수정(기능명세서 50) 화면이 채우고 저장하는 값.
///
/// 명세 없음: 수정 API가 아직 없다. 조회([BandProfile])는 표시 이름을 주지만 칩은 서버 코드로
/// 고르므로, 수정 화면은 코드로 된 이 값을 따로 받아 그대로 다시 보낸다는 제안이다
/// (`docs/api/band-profile.md`). 팀원 수는 수정 화면에 없다.
@freezed
abstract class BandProfileForm with _$BandProfileForm {
  const factory BandProfileForm({
    required String name,

    /// 고른 순서대로. `BandDraft.genreCustomCode`가 있으면 [genreCustomName]을 보낸다.
    required List<String> genreCodes,
    String? genreCustomName,

    /// 고른 순서대로. `BandDraft.positionCustomCode`가 있으면 [positionCustomName]을 보낸다.
    required List<String> positionCodes,
    String? positionCustomName,

    required String careerLevel,

    /// 시·도 코드.
    required String regionCode,

    /// 화면에서는 필수. 예전에 비워 둔 밴드면 빈 문자열로 받는다.
    @Default('') String introduction,
    String? profileImageUrl,

    /// 입력한 주소 그대로. 칩에 보일 이름(`@계정`)은 서버가 정한다고 가정한다.
    @Default(<String>[]) List<String> snsUrls,
    @Default(<BandMedia>[]) List<BandMedia> media,
  }) = _BandProfileForm;

  /// SNS 링크 최대 개수 (Figma "링크는 최대 5개까지").
  static const snsUrlMax = 5;

  /// 사진·영상 최대 개수 (Figma "최대 10개까지").
  static const mediaMax = 10;
}
