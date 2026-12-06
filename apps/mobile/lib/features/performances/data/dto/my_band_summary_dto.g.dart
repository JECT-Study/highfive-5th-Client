// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'my_band_summary_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MyBandSummaryDto _$MyBandSummaryDtoFromJson(Map<String, dynamic> json) =>
    MyBandSummaryDto(
      bandId: MyBandSummaryDto._positiveId(json['bandId']),
      name: MyBandSummaryDto._name(json['name']),
      role: $enumDecode(_$MyBandRoleEnumMap, json['role']),
    );

const _$MyBandRoleEnumMap = {
  MyBandRole.leader: 'LEADER',
  MyBandRole.member: 'MEMBER',
};
