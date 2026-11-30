import 'package:flutter/material.dart';

import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../models/ticket_role.dart';
import 'ticket_sharing_preview.dart';

/// 생성된 합성 페이지 안에서만 보이는 진입점. 운영체제 공유 시트는 열지 않는다.
class TicketSharingEntry extends StatelessWidget {
  const TicketSharingEntry({super.key, required this.scope, this.isCurrent});

  final TicketPageScope scope;
  final bool Function()? isCurrent;

  bool get _canOpen =>
      scope.role == TicketRole.organizer &&
      scope.actorId == ticketPreviewActorId &&
      scope.concertId == ticketPreviewConcertId &&
      (isCurrent?.call() ?? true);

  @override
  Widget build(BuildContext context) {
    if (!_canOpen) return const SizedBox.shrink();
    return AppButton(
      key: const ValueKey('ticketSharing_open'),
      label: '공유 미리보기',
      onPressed: () async {
        if (!context.mounted || !_canOpen) return;
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (context) => Scaffold(
              appBar: const AppTopBar(title: '티켓 신청'),
              body: SafeArea(
                child: TicketSharingPreview(
                  role: scope.role,
                  isCurrent: isCurrent,
                  onReturn: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
