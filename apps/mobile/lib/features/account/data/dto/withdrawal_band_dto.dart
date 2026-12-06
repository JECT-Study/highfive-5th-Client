import 'package:json_annotation/json_annotation.dart';

part 'withdrawal_band_dto.g.dart';

/// `GET /api/v1/users/me/bands`의 밴드 한 줄. 탈퇴 확인에 필요한 필드만 읽는다 (방 코드는 읽지 않는다).
@JsonSerializable(createToJson: false)
class WithdrawalMyBandDto {
  const WithdrawalMyBandDto({
    required this.bandId,
    required this.name,
    required this.role,
  });

  factory WithdrawalMyBandDto.fromJson(Map<String, dynamic> json) =>
      _$WithdrawalMyBandDtoFromJson(json);

  final int bandId;
  final String name;
  final WithdrawalBandRole role;
}

/// `GET /api/v1/bands/{bandId}`에서 팀원 역할만 읽는다.
@JsonSerializable(createToJson: false)
class WithdrawalBandMembersDto {
  const WithdrawalBandMembersDto({this.members = const []});

  factory WithdrawalBandMembersDto.fromJson(Map<String, dynamic> json) =>
      _$WithdrawalBandMembersDtoFromJson(json);

  final List<WithdrawalBandMemberDto> members;

  /// 대표자(나)를 뺀 팀원 수.
  int get teammateCount => members
      .where((member) => member.role != WithdrawalBandRole.leader)
      .length;
}

@JsonSerializable(createToJson: false)
class WithdrawalBandMemberDto {
  const WithdrawalBandMemberDto({required this.role});

  factory WithdrawalBandMemberDto.fromJson(Map<String, dynamic> json) =>
      _$WithdrawalBandMemberDtoFromJson(json);

  @JsonKey(unknownEnumValue: WithdrawalBandRole.member)
  final WithdrawalBandRole role;
}

@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum WithdrawalBandRole { leader, member }
