import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/ticket_reversal.dart';
import '../../models/ticket_roster_scope.dart';
import '../providers/ticket_reversal_providers.dart';

final ticketReversalViewModelProvider = NotifierProvider.autoDispose
    .family<
      TicketReversalViewModel,
      TicketReversalCommandState,
      TicketRosterScope
    >(
      TicketReversalViewModel.new,
      dependencies: [ticketReversalRepositoryProvider],
    );

class TicketReversalCommandState {
  const TicketReversalCommandState({
    this.applicationId,
    this.result = const AsyncData(null),
  });

  final String? applicationId;
  final AsyncValue<void> result;
}

class TicketReversalViewModel extends Notifier<TicketReversalCommandState> {
  TicketReversalViewModel(this.scope, {this.isCurrent});

  final TicketRosterScope scope;
  final bool Function()? isCurrent;

  @override
  TicketReversalCommandState build() => const TicketReversalCommandState();

  Future<void> reverse(
    String applicationId,
    TicketReversalAction action,
  ) async {
    if (!ref.mounted || state.result.isLoading || isCurrent?.call() == false) {
      return;
    }
    state = TicketReversalCommandState(
      applicationId: applicationId,
      result: const AsyncLoading(),
    );
    final result = await AsyncValue.guard(() {
      return ref
          .read(ticketReversalRepositoryProvider)
          .reverse(scope, applicationId, action);
    });
    if (ref.mounted && isCurrent?.call() != false) {
      state = TicketReversalCommandState(
        applicationId: applicationId,
        result: result,
      );
    }
  }
}
