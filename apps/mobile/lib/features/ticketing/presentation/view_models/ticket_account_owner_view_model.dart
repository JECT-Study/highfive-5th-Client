import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/ticket_account_owner.dart';
import '../providers/ticket_account_owner_providers.dart';

class TicketAccountOwnerState {
  const TicketAccountOwnerState({
    required this.snapshot,
    this.selectedId,
    this.failure,
    this.team = TicketOwnerTeam.a,
  });

  final TicketAccountOwnerSnapshot snapshot;
  final String? selectedId;
  final TicketAccountOwnerFailure? failure;
  final TicketOwnerTeam team;

  List<TicketOwnerMember> get visibleMembers => snapshot.members
      .where((member) => member.teams.contains(team))
      .toList(growable: false);

  TicketOwnerMember? get selectedMember {
    for (final member in snapshot.members) {
      if (member.id == selectedId) return member;
    }
    return null;
  }

  bool get canAssign =>
      snapshot.actor.canManageAccountOwner &&
      selectedMember != null &&
      selectedId != snapshot.owner?.id;
}

final ticketAccountOwnerProvider = NotifierProvider.autoDispose
    .family<
      TicketAccountOwnerViewModel,
      TicketAccountOwnerState,
      TicketOwnerScope
    >(
      TicketAccountOwnerViewModel.new,
      dependencies: [ticketAccountOwnerRepositoryProvider],
    );

class TicketAccountOwnerViewModel extends Notifier<TicketAccountOwnerState> {
  TicketAccountOwnerViewModel(this.scope);

  final TicketOwnerScope scope;

  @override
  TicketAccountOwnerState build() {
    final repository = ref.watch(ticketAccountOwnerRepositoryProvider);
    final subscription = repository.changes.listen((concertId) {
      if (concertId == scope.concertId && ref.mounted) {
        state = TicketAccountOwnerState(
          snapshot: repository.read(scope),
          team: state.team,
        );
      }
    });
    ref.onDispose(subscription.cancel);
    return TicketAccountOwnerState(snapshot: repository.read(scope));
  }

  void selectTeam(TicketOwnerTeam team) {
    if (!state.snapshot.actor.canManageAccountOwner) return;
    state = TicketAccountOwnerState(
      snapshot: state.snapshot,
      selectedId: state.selectedMember?.teams.contains(team) == true
          ? state.selectedId
          : null,
      team: team,
    );
  }

  void select(String memberId) {
    final snapshot = state.snapshot;
    if (!snapshot.actor.canManageAccountOwner) return;
    if (!state.visibleMembers.any((member) => member.id == memberId)) {
      state = TicketAccountOwnerState(
        snapshot: snapshot,
        failure: TicketAccountOwnerFailure.unknownMember,
        team: state.team,
      );
      return;
    }
    state = TicketAccountOwnerState(
      snapshot: snapshot,
      selectedId: memberId,
      team: state.team,
    );
  }

  void assign() {
    if (!state.canAssign) return;
    final memberId = state.selectedId!;
    _command(() {
      return ref
          .read(ticketAccountOwnerRepositoryProvider)
          .assign(scope, memberId);
    });
  }

  void revoke() {
    _command(() {
      return ref.read(ticketAccountOwnerRepositoryProvider).revoke(scope);
    });
  }

  void _command(TicketAccountOwnerSnapshot Function() command) {
    try {
      state = TicketAccountOwnerState(snapshot: command(), team: state.team);
    } on TicketAccountOwnerException catch (error) {
      state = TicketAccountOwnerState(
        snapshot: state.snapshot,
        selectedId: state.selectedId,
        failure: error.reason,
        team: state.team,
      );
    }
  }
}
