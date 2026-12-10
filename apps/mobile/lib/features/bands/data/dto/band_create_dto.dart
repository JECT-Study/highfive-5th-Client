import 'package:json_annotation/json_annotation.dart';

import '../../models/created_band.dart';

part 'band_create_dto.g.dart';

/// `POST /api/v1/bands` 요청 본문 (docs/api/band-create.md).
/// 직접 입력 값·소개·사진이 없으면 `null`을 그대로 보낸다.
@JsonSerializable(createFactory: false)
class BandCreateRequestDto {
  const BandCreateRequestDto({
    required this.name,
    required this.genreCodes,
    required this.genreCustomName,
    required this.positionCodes,
    required this.positionCustomName,
    required this.careerLevel,
    required this.memberCount,
    required this.regionCode,
    required this.districtCodes,
    required this.introduction,
    required this.profileImageUrl,
  });

  final String name;

  /// `ETC`(기타)가 있으면 [genreCustomName]이 필요하다.
  final List<String> genreCodes;
  final String? genreCustomName;

  /// `CUSTOM`(직접입력)이 있으면 [positionCustomName]이 필요하다.
  final List<String> positionCodes;
  final String? positionCustomName;

  /// `CAREER_LEVEL` 코드.
  final String careerLevel;

  /// 생성 시 팀원 수. 서버 허용 범위는 1~99.
  final int memberCount;

  /// `REGION` 코드 (시·도).
  final String regionCode;

  /// 선택한 시·군·구 코드 목록. 시·도 전체를 선택하면 `ALL` 하나를 보낸다.
  final List<String> districtCodes;

  /// 최대 200자. 비우면 `null`.
  final String? introduction;

  /// 업로드 URL 발급에서 받은 `fileUrl`. 건너뛰면 `null`.
  final String? profileImageUrl;

  Map<String, dynamic> toJson() => _$BandCreateRequestDtoToJson(this);
}

/// `POST /api/v1/bands` 응답의 `data`.
@JsonSerializable(createToJson: false)
class BandCreateResponseDto {
  const BandCreateResponseDto({
    required this.bandId,
    required this.name,
    required this.inviteCode,
  });

  factory BandCreateResponseDto.fromJson(Map<String, dynamic> json) =>
      _$BandCreateResponseDtoFromJson(json);

  final int bandId;
  final String name;

  /// 방 코드 (영문 대문자+숫자 4자리).
  final String inviteCode;

  CreatedBand toModel() => (id: bandId, name: name, inviteCode: inviteCode);
}
