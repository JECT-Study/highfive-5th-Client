import 'package:json_annotation/json_annotation.dart';

import '../../models/band_name_check_result.dart';

part 'band_name_availability_dto.g.dart';

/// `GET /api/v1/bands/name-availability` 응답의 `data` (docs/api/band-create.md).
/// 중복·형식 오류도 에러가 아니라 `available: false`로 온다.
@JsonSerializable(createToJson: false)
class BandNameAvailabilityDto {
  const BandNameAvailabilityDto({required this.available, this.reason});

  factory BandNameAvailabilityDto.fromJson(Map<String, dynamic> json) =>
      _$BandNameAvailabilityDtoFromJson(json);

  final bool available;

  /// `INVALID_LENGTH` / `INVALID_CHARACTER` / `DUPLICATED`. 쓸 수 있으면 `null`.
  final String? reason;

  /// 모르는 사유면 [BandNameCheckResult.unavailable]. 서버가 사유를 추가해도 통과시키지 않는다.
  BandNameCheckResult toModel() {
    if (available) return BandNameCheckResult.available;
    return switch (reason) {
      'INVALID_LENGTH' => BandNameCheckResult.invalidLength,
      'INVALID_CHARACTER' => BandNameCheckResult.invalidCharacter,
      'DUPLICATED' => BandNameCheckResult.duplicated,
      _ => BandNameCheckResult.unavailable,
    };
  }
}
