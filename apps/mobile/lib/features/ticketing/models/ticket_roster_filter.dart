import 'ticket_applicant.dart';

enum TicketRosterFilter { all, pending, confirmed, onSite, entered, cancelled }

/// 표시가 허용된 값만 검색한다. 숨긴 필드의 일치 여부도 반환하지 않는다.
class TicketRosterQuery {
  const TicketRosterQuery({
    this.filter = TicketRosterFilter.all,
    this.text = '',
    this.bandId,
  });

  final TicketRosterFilter filter;
  final String text;
  final String? bandId;

  bool matches(TicketApplicant applicant) {
    if (!applicant.isReadable) return false;
    final matchesFilter = switch (filter) {
      TicketRosterFilter.all => true,
      TicketRosterFilter.pending =>
        applicant.status == TicketApplicationStatus.pending,
      TicketRosterFilter.confirmed =>
        applicant.status == TicketApplicationStatus.confirmed,
      TicketRosterFilter.onSite =>
        applicant.channel == TicketApplicationChannel.onSite,
      TicketRosterFilter.entered => applicant.enteredCount > 0,
      TicketRosterFilter.cancelled =>
        applicant.status == TicketApplicationStatus.cancelled,
    };
    final needle = text.trim().toLowerCase();
    return matchesFilter &&
        (bandId == null || applicant.bandId == bandId) &&
        (applicant.maskedLabel.toLowerCase().contains(needle) ||
            (applicant.depositorLabel?.toLowerCase().contains(needle) ??
                false));
  }
}
