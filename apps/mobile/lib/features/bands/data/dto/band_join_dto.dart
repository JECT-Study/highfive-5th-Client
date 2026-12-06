import 'package:json_annotation/json_annotation.dart';

import '../../models/joined_band.dart';

part 'band_join_dto.g.dart';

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
