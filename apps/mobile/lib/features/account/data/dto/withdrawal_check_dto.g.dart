// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'withdrawal_check_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WithdrawalCheckDto _$WithdrawalCheckDtoFromJson(
  Map<String, dynamic> json,
) => WithdrawalCheckDto(
  withdrawable: json['withdrawable'] as bool,
  blockers:
      (json['blockers'] as List<dynamic>?)
          ?.map((e) => WithdrawalBlockerDto.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  bandsToDelete:
      (json['bandsToDelete'] as List<dynamic>?)
          ?.map(
            (e) =>
                WithdrawalBandToDeleteDto.fromJson(e as Map<String, dynamic>),
          )
          .toList() ??
      const [],
);

WithdrawalBlockerDto _$WithdrawalBlockerDtoFromJson(
  Map<String, dynamic> json,
) => WithdrawalBlockerDto(
  type: $enumDecode(
    _$WithdrawalBlockerTypeEnumMap,
    json['type'],
    unknownValue: WithdrawalBlockerType.unknown,
  ),
  bandId: (json['bandId'] as num).toInt(),
  bandName: json['bandName'] as String,
  memberCount: (json['memberCount'] as num?)?.toInt(),
  concertTitle: json['concertTitle'] as String?,
);

const _$WithdrawalBlockerTypeEnumMap = {
  WithdrawalBlockerType.leaderHasMembers: 'LEADER_HAS_MEMBERS',
  WithdrawalBlockerType.concertNotEnded: 'CONCERT_NOT_ENDED',
  WithdrawalBlockerType.refundPending: 'REFUND_PENDING',
  WithdrawalBlockerType.unknown: 'unknown',
};

WithdrawalBandToDeleteDto _$WithdrawalBandToDeleteDtoFromJson(
  Map<String, dynamic> json,
) => WithdrawalBandToDeleteDto(
  bandId: (json['bandId'] as num).toInt(),
  bandName: json['bandName'] as String,
);
