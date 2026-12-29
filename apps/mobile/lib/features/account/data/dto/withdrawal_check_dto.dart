import 'package:json_annotation/json_annotation.dart';

import '../../models/withdrawal_check.dart';

part 'withdrawal_check_dto.g.dart';

/// `GET /api/v1/users/me/withdrawal-check`의 `data`.
/// 막는 항목이 있어도 200이고 `withdrawable`이 false다.
@JsonSerializable(createToJson: false)
class WithdrawalCheckDto {
  const WithdrawalCheckDto({
    required this.withdrawable,
    this.blockers = const [],
    this.bandsToDelete = const [],
  });

  factory WithdrawalCheckDto.fromJson(Map<String, dynamic> json) =>
      _$WithdrawalCheckDtoFromJson(json);

  final bool withdrawable;
  final List<WithdrawalBlockerDto> blockers;
  final List<WithdrawalBandToDeleteDto> bandsToDelete;

  /// 서버가 막는다고 했는데 항목이 없으면 모르는 이유 하나로 막는다.
  WithdrawalCheck toModel() => WithdrawalCheck(
    blockers: [
      for (final blocker in blockers) blocker.toModel(),
      if (!withdrawable && blockers.isEmpty)
        (
          type: WithdrawalBlockerType.unknown,
          bandId: 0,
          bandName: '',
          memberCount: null,
          concertTitle: null,
        ),
    ],
    deletedBands: [
      for (final band in bandsToDelete) (id: band.bandId, name: band.bandName),
    ],
  );
}

@JsonSerializable(createToJson: false)
class WithdrawalBlockerDto {
  const WithdrawalBlockerDto({
    required this.type,
    required this.bandId,
    required this.bandName,
    this.memberCount,
    this.concertTitle,
  });

  factory WithdrawalBlockerDto.fromJson(Map<String, dynamic> json) =>
      _$WithdrawalBlockerDtoFromJson(json);

  @JsonKey(unknownEnumValue: WithdrawalBlockerType.unknown)
  final WithdrawalBlockerType type;
  final int bandId;
  final String bandName;

  /// 이 밴드의 현재 팀원 수 (대표자 포함).
  final int? memberCount;

  /// `LEADER_HAS_MEMBERS`면 null.
  final String? concertTitle;

  WithdrawalBlocker toModel() => (
    type: type,
    bandId: bandId,
    bandName: bandName,
    memberCount: memberCount,
    concertTitle: concertTitle,
  );
}

@JsonSerializable(createToJson: false)
class WithdrawalBandToDeleteDto {
  const WithdrawalBandToDeleteDto({
    required this.bandId,
    required this.bandName,
  });

  factory WithdrawalBandToDeleteDto.fromJson(Map<String, dynamic> json) =>
      _$WithdrawalBandToDeleteDtoFromJson(json);

  final int bandId;
  final String bandName;
}
