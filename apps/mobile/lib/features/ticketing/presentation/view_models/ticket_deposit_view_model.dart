import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/ticket_deposit_confirmation.dart';
import '../../models/ticket_roster_scope.dart';
import '../../data/repositories/ticket_deposit_repository.dart';
import '../providers/ticket_deposit_providers.dart';

final ticketDepositViewModelProvider = AsyncNotifierProvider.autoDispose
    .family<TicketDepositViewModel, void, TicketRosterScope>(
      TicketDepositViewModel.new,
      retry: (_, _) => null,
      dependencies: [ticketDepositRepositoryProvider],
    );

class TicketDepositViewModel extends AsyncNotifier<void> {
  TicketDepositViewModel(this.scope, {this.isCurrent});

  final TicketRosterScope scope;
  final bool Function()? isCurrent;
  late TicketDepositRepository _repository;

  @override
  FutureOr<void> build() {
    _repository = ref.watch(ticketDepositRepositoryProvider);
  }

  Future<void> confirm(Set<String> applicationIds) async {
    if (!ref.mounted || state.isLoading || isCurrent?.call() == false) return;
    final repository = _repository;
    state = const AsyncLoading();
    try {
      await repository.confirmDeposits(scope, Set.unmodifiable(applicationIds));
      if (ref.mounted && isCurrent?.call() != false) {
        state = const AsyncData(null);
      }
    } on TicketDepositFailure catch (error, stackTrace) {
      if (ref.mounted && isCurrent?.call() != false) {
        state = AsyncError(error, stackTrace);
      }
    }
  }
}
