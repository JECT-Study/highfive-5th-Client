import 'package:json_annotation/json_annotation.dart';

import '../../models/joined_band.dart';

part 'band_join_dto.g.dart';

/// `GET /api/v1/bands/preview` 응답의 `data`: 합류 전에 확인 시트에 보일 밴드 (docs/api/band-join.md).
///
/// 장르·연주 기간은 코드로 온다. 표시 이름은 저장소가 `GET /api/v1/codes`로 바꾼다.
@JsonSerializable(createToJson: false)
class BandPreviewResponseDto {
  const BandPreviewResponseDto({
    required this.bandId,
    required this.name,
    required this.profileImageUrl,
    required this.leaderNickname,
    required this.genreCodes,
    required this.genreCustomName,
    required this.careerLevel,
    required this.introduction,
  });

  factory BandPreviewResponseDto.fromJson(Map<String, dynamic> json) =>
      _$BandPreviewResponseDtoFromJson(json);

  final int bandId;
  final String name;

  /// 밴드 대표 사진. 없으면 null.
  final String? profileImageUrl;

  /// 대표자 닉네임. 대표자가 아직 프로필을 만들지 않았으면 null.
  final String? leaderNickname;

  /// `ETC`(기타)가 있으면 [genreCustomName]에 직접 입력 값이 온다.
  @JsonKey(defaultValue: <String>[])
  final List<String> genreCodes;
  final String? genreCustomName;

  /// `CAREER_LEVEL` 코드 (`UNDER_1Y`·`Y1_TO_3`·`OVER_3Y`).
  final String? careerLevel;

  @JsonKey(defaultValue: '')
  final String introduction;
}

/// `POST /api/v1/bands/join` 요청 본문 (docs/api/band-join.md).
@JsonSerializable(createFactory: false)
class BandJoinRequestDto {
  const BandJoinRequestDto({required this.inviteCode});

  /// 영문 대문자+숫자 4자리 방 코드.
  final String inviteCode;

  Map<String, dynamic> toJson() => _$BandJoinRequestDtoToJson(this);
}

/// `POST /api/v1/bands/join` 응답의 `data`.
@JsonSerializable(createToJson: false)
class BandJoinResponseDto {
  const BandJoinResponseDto({required this.bandId, required this.name});

  factory BandJoinResponseDto.fromJson(Map<String, dynamic> json) =>
      _$BandJoinResponseDtoFromJson(json);

  final int bandId;
  final String name;

  JoinedBand toModel() => (id: bandId, name: name);
}
