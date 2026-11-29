import 'package:freezed_annotation/freezed_annotation.dart';

part 'band_draft.freezed.dart';

/// 만들 밴드 입력 (docs/api/band-create.md `POST /bands`).
/// 장르·포지션·연주 기간·지역은 서버 코드 그대로 담는다 (예: `ROCK`, `SEOUL`).
@freezed
abstract class BandDraft with _$BandDraft {
  const factory BandDraft({
    required String name,

    /// 고른 순서대로. [genreCustomCode]가 있으면 [genreCustomName]을 보낸다.
    required List<String> genreCodes,
    String? genreCustomName,

    /// 고른 순서대로. [positionCustomCode]가 있으면 [positionCustomName]을 보낸다.
    required List<String> positionCodes,
    String? positionCustomName,

    required String careerLevel,

    /// 1~20.
    required int memberCount,

    /// 시·도 코드.
    required String regionCode,

    /// 화면에서는 필수(기능명세서 4). 서버는 선택이라 비어 있으면 null로 보낸다.
    String? introduction,

    /// 업로드한 사진 주소. 건너뛰면 null (기본 이미지).
    String? profileImageUrl,
  }) = _BandDraft;

  /// 장르 "직접입력" 코드 (서버 이름은 기타).
  static const genreCustomCode = 'ETC';

  /// 포지션 "직접입력" 코드.
  static const positionCustomCode = 'CUSTOM';
}
