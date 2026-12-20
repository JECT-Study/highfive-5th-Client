import 'package:freezed_annotation/freezed_annotation.dart';

part 'band_profile_form.freezed.dart';

/// 밴드 프로필 수정(기능명세서 50)이 읽어 채우고 저장하는 값 (docs/api/band-profile.md "프로필 수정").
///
/// `GET /api/v1/bands/{bandId}`의 코드를 그대로 담고 `PUT /api/v1/bands/{bandId}`로 통째로 보낸다.
/// SNS·영상·사진은 각각 순서를 유지해 전체 목록을 보낸다. 빈 목록은 모두 삭제한다.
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

    /// [regionCode]의 시·군·구 코드. 시·도 전체는 `ALL` 하나만 담는다.
    required List<String> districtCodes,

    /// 필수. 예전에 비워 둔 밴드면 빈 글자로 읽는다.
    @Default('') String introduction,

    /// 대표 사진 주소. 없으면 null(기본 이미지).
    String? profileImageUrl,

    /// 입력한 주소 그대로. 칩 글자는 프로필 화면이 주소에서 만든다.
    @Default(<String>[]) List<String> snsUrls,

    /// 올린 사진 주소 (표시 순서).
    @Default(<String>[]) List<String> photoUrls,

    /// 별도로 편집하는 영상 링크 (표시 순서).
    @Default(<String>[]) List<String> videoUrls,
  }) = _BandProfileForm;

  /// SNS 링크 최대 개수 (서버 BandUpdateRequest).
  static const snsUrlMax = 3;

  /// 영상 링크 최대 개수.
  static const videoUrlMax = 5;

  /// 링크 한 개의 최대 길이.
  static const urlMaxLength = 500;

  /// 사진 최대 개수.
  static const photoMax = 10;
}
