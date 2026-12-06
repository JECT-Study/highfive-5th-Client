// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'withdrawal_band_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WithdrawalMyBandDto _$WithdrawalMyBandDtoFromJson(Map<String, dynamic> json) =>
    WithdrawalMyBandDto(
      bandId: (json['bandId'] as num).toInt(),
      name: json['name'] as String,
      role: $enumDecode(_$WithdrawalBandRoleEnumMap, json['role']),
    );

const _$WithdrawalBandRoleEnumMap = {
  WithdrawalBandRole.leader: 'LEADER',
  WithdrawalBandRole.member: 'MEMBER',
};

WithdrawalBandMembersDto _$WithdrawalBandMembersDtoFromJson(
  Map<String, dynamic> json,
) => WithdrawalBandMembersDto(
  members:
      (json['members'] as List<dynamic>?)
          ?.map(
            (e) => WithdrawalBandMemberDto.fromJson(e as Map<String, dynamic>),
          )
          .toList() ??
      const [],
);

WithdrawalBandMemberDto _$WithdrawalBandMemberDtoFromJson(
  Map<String, dynamic> json,
) => WithdrawalBandMemberDto(
  role: $enumDecode(
    _$WithdrawalBandRoleEnumMap,
    json['role'],
    unknownValue: WithdrawalBandRole.member,
  ),
);
