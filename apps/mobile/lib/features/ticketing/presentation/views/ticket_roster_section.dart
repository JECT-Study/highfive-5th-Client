import 'package:flutter/widgets.dart';

import '../../models/ticket_roster_scope.dart';
import 'ticket_roster_view.dart';

/// J159 TicketPageView.createdBuilder처럼 이미 스크롤하는 탭에 넣는다.
/// Layout: 부모 세로 스크롤을 공유하고 내부에 세로 ListView를 만들지 않는다.
class TicketRosterSection extends StatelessWidget {
  const TicketRosterSection({super.key, required this.scope});

  final TicketRosterScope scope;

  @override
  Widget build(BuildContext context) {
    return TicketRosterView(scope: scope, embedded: true);
  }
}
