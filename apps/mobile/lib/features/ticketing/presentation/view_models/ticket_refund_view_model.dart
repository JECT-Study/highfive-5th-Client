import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/ticket_refund_detail.dart';
import '../../models/ticket_roster_scope.dart';
import '../../data/repositories/ticket_deposit_repository.dart';
import '../providers/ticket_roster_providers.dart';

final ticketRefundViewModelProvider = NotifierProvider.autoDispose
    .family<TicketRefundViewModel, TicketRefundDetail?, TicketRosterScope>(
      TicketRefundViewModel.new,
      dependencies: [
        ticketRefundRepositoryProvider,
        ticketRosterActorScopeProvider,
      ],
    );

/// 열람 결과를 목록·검색 상태와 공유하지 않고 상세의 수명만 소유한다.
class TicketRefundViewModel extends Notifier<TicketRefundDetail?> {
  TicketRefundViewModel(this.scope);
  final TicketRosterScope scope;
  TicketRefundDetail? _owned;

  @override
  TicketRefundDetail? build() {
    final repository = ref.watch(ticketRefundRepositoryProvider);
    final subscription = repository.changes.listen((concertId) {
      if (concertId == scope.concertId && state?.placeholder == null) {
        state = null;
      }
    });
    ref.onDispose(subscription.cancel);
    if (repository case TicketDepositRepository mutations) {
      final rows = mutations.rowChanges.listen((concertId) {
        if (concertId == scope.concertId && state?.placeholder == null) {
          state = null;
        }
      });
      ref.onDispose(rows.cancel);
    }
    ref.onDispose(() {
      final owned = _owned;
      _owned = null;
      if (owned != null) {
        repository.closeRefund(owned);
      }
    });
    final actor = ref.watch(ticketRosterActorScopeProvider);
    void changed() => close();
    actor?.addListener(changed);
    ref.onDispose(() => actor?.removeListener(changed));
    return null;
  }

  TicketRefundDetail? open(String applicationId) {
    if (_owned != null) {
      return null;
    }
    try {
      final detail = ref
          .read(ticketRefundRepositoryProvider)
          .openRefund(scope, applicationId);
      state = _owned = detail;
      return detail;
    } on TicketRosterFailure {
      state = null;
      return null;
    }
  }

  void close([TicketRefundDetail? detail]) {
    if (!ref.mounted) {
      return;
    }
    final owned = _owned;
    if (owned == null || (detail != null && !identical(detail, owned))) {
      return;
    }
    ref.read(ticketRefundRepositoryProvider).closeRefund(owned);
    _owned = null;
    state = null;
  }
}
