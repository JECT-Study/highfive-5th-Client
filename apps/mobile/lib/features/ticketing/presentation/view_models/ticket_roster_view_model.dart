import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/ticket_roster_repository.dart';
import '../../data/repositories/ticket_deposit_repository.dart';
import '../../models/ticket_applicant.dart';
import '../../models/ticket_roster_filter.dart';
import '../../models/ticket_roster_scope.dart';
import '../providers/ticket_roster_providers.dart';

final ticketRosterViewModelProvider = NotifierProvider.autoDispose
    .family<
      TicketRosterViewModel,
      AsyncValue<TicketRosterState>,
      TicketRosterScope
    >(
      TicketRosterViewModel.new,
      dependencies: [
        ticketRosterRepositoryProvider,
        ticketRosterActorScopeProvider,
      ],
    );

class TicketRosterState {
  TicketRosterState({
    required List<TicketApplicant> applicants,
    this.query = const TicketRosterQuery(),
  }) : applicants = List.unmodifiable(applicants);

  final List<TicketApplicant> applicants;
  final TicketRosterQuery query;

  List<TicketApplicant> get visible =>
      applicants.where(query.matches).toList(growable: false);

  Map<String, String> get bands => {
    for (final applicant in applicants)
      if (applicant.isReadable) applicant.bandId: applicant.bandLabel,
  };

  int count(TicketRosterFilter filter) => applicants
      .where(TicketRosterQuery(filter: filter, bandId: query.bandId).matches)
      .length;
}

/// AsyncNotifier는 refresh 때 이전 값을 보존한다. 이 명단은 권한 변경 즉시
/// 이전 투영을 제거해야 하므로 로딩/결과 상태를 직접 소유한다.
class TicketRosterViewModel extends Notifier<AsyncValue<TicketRosterState>> {
  TicketRosterViewModel(this.scope);

  final TicketRosterScope scope;
  int _generation = 0;
  TicketRosterQuery _query = const TicketRosterQuery();
  TicketRosterQuery get query => _query;

  @override
  AsyncValue<TicketRosterState> build() {
    _query = const TicketRosterQuery();
    final repository = ref.watch(ticketRosterRepositoryProvider);
    final actorScope = ref.watch(ticketRosterActorScopeProvider);
    if (actorScope != null) {
      void onActorChanged() {
        if (!ref.mounted) return;
        ++_generation;
        _query = const TicketRosterQuery();
        if (_isCurrentActor) {
          retry();
        } else {
          state = AsyncError(
            const TicketRosterFailure(TicketRosterFailureReason.denied),
            StackTrace.current,
          );
        }
      }

      actorScope.addListener(onActorChanged);
      ref.onDispose(() => actorScope.removeListener(onActorChanged));
    }
    final subscription = repository.changes.listen((concertId) {
      if (concertId == scope.concertId) retry();
    });
    ref.onDispose(subscription.cancel);
    final rowChanges = switch (repository) {
      TicketDepositRepository mutations => mutations.rowChanges,
      _ => null,
    };
    if (rowChanges != null) {
      final rowSubscription = rowChanges.listen((concertId) {
        if (concertId == scope.concertId) _refreshRows();
      });
      ref.onDispose(rowSubscription.cancel);
    }
    ref.onDispose(() => _generation++);
    unawaited(_read(repository, ++_generation));
    return const AsyncLoading();
  }

  Future<void> _read(TicketRosterRepository repository, int generation) async {
    final result = await AsyncValue.guard(() async {
      if (!_isCurrentActor) {
        throw const TicketRosterFailure(TicketRosterFailureReason.denied);
      }
      return TicketRosterState(
        applicants: await repository.load(scope),
        query: _query,
      );
    });
    if (ref.mounted && generation == _generation) state = result;
  }

  bool get _isCurrentActor {
    final selected = ref.read(ticketRosterActorScopeProvider)?.value;
    return selected == null ||
        (selected.concertId == scope.concertId &&
            selected.actorId == scope.actorId);
  }

  void retry() {
    _query = const TicketRosterQuery();
    _refreshRows(conceal: true);
  }

  void _refreshRows({bool conceal = false}) {
    if (conceal || !state.hasValue) {
      state = const AsyncLoading();
    }
    unawaited(_read(ref.read(ticketRosterRepositoryProvider), ++_generation));
  }

  void setSearch(String text) {
    final current = state.value;
    if (current == null || state.isLoading) return;
    _setQuery(
      current,
      TicketRosterQuery(
        text: text,
        filter: current.query.filter,
        bandId: current.query.bandId,
      ),
    );
  }

  void setFilter(TicketRosterFilter filter) {
    final current = state.value;
    if (current == null || state.isLoading) return;
    _setQuery(
      current,
      TicketRosterQuery(
        text: current.query.text,
        filter: filter,
        bandId: current.query.bandId,
      ),
    );
  }

  void setBand(String? bandId) {
    final current = state.value;
    if (current == null || state.isLoading) return;
    if (bandId != null && !current.bands.containsKey(bandId)) return;
    _setQuery(
      current,
      TicketRosterQuery(
        text: current.query.text,
        filter: current.query.filter,
        bandId: bandId,
      ),
    );
  }

  void _setQuery(TicketRosterState current, TicketRosterQuery query) {
    _query = query;
    state = AsyncData(
      TicketRosterState(applicants: current.applicants, query: query),
    );
  }
}
