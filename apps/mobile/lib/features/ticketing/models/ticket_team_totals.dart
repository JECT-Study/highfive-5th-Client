import 'ticket_applicant.dart';

/// 명세 없음: 원화·입장 인원의 로컬 합계. 신청자 표기나 연락처는 담지 않는다.
typedef TicketTeamTotal = ({
  String bandId,
  String label,
  int amount,
  int entered,
});

class TicketTeamTotals {
  TicketTeamTotals._(this.teams, this.amount, this.entered);

  final List<TicketTeamTotal> teams;
  final int amount;
  final int entered;

  /// 검색·상태 필터를 적용하기 전, 이 행위자에게 허용된 공연 명단에서 계산한다.
  factory TicketTeamTotals.fromRows(Iterable<TicketApplicant> rows) {
    final teams = <String, TicketTeamTotal>{};
    var amount = 0;
    var entered = 0;
    for (final row in rows) {
      if (!row.isReadable) continue;
      final eligible =
          row.status == TicketApplicationStatus.confirmed ||
          row.status == TicketApplicationStatus.entered;
      final paid = eligible ? row.depositedAmount : 0;
      final admissions = eligible ? row.enteredCount : 0;
      final team = teams[row.bandId];
      teams[row.bandId] = (
        bandId: row.bandId,
        label: row.bandLabel,
        amount: (team?.amount ?? 0) + paid,
        entered: (team?.entered ?? 0) + admissions,
      );
      amount += paid;
      entered += admissions;
    }
    final ordered = teams.values.toList()
      ..sort((left, right) => left.bandId.compareTo(right.bandId));
    return TicketTeamTotals._(List.unmodifiable(ordered), amount, entered);
  }
}
