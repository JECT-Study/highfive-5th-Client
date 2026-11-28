import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/synthetic_entry_repository.dart';
import '../../models/entry_ticket.dart';
import '../providers/entry_providers.dart';

final entryViewModelProvider =
    NotifierProvider.autoDispose<EntryViewModel, EntryState>(
      EntryViewModel.new,
      dependencies: [entryRepositoryProvider],
    );

class EntryState {
  const EntryState({
    required this.scope,
    required this.totals,
    this.result,
    this.searching = false,
    this.query = '',
    this.matches = const [],
  });

  final EntryScope scope;
  final EntryTotals? totals;
  final EntryResult? result;
  final bool searching;
  final String query;
  final List<EntrySearchRow> matches;
}

/// 메모리 명령은 동기적으로 완료된다. 카메라/서버 요청 또는 지연된 응답은 없다.
class EntryViewModel extends Notifier<EntryState> {
  late SyntheticEntryRepository _repository;

  @override
  EntryState build() {
    _repository = ref.watch(entryRepositoryProvider);
    final scope = _repository.scope;
    return EntryState(scope: scope, totals: _repository.totals(scope));
  }

  void scan(String ticketId) {
    if (state.searching || state.result != null) return;
    _show(_repository.inspect(state.scope, ticketId));
  }

  void openSearch() {
    if (state.result != null) return;
    _showSearch('');
  }

  void search(String query) {
    if (!state.searching) return;
    _showSearch(query);
  }

  void selectBooking(String bookingId) {
    if (!state.searching || state.result != null) return;
    final latest = _repository.search(state.scope, state.query);
    if (latest == null) {
      _show(const EntryResult(EntryVerdict.denied));
      return;
    }
    final selected = latest.where((row) => row.booking.id == bookingId);
    if (selected.isEmpty) {
      _showSearch(state.query);
      return;
    }
    _show(selected.single.result);
  }

  void closeSearch() {
    state = EntryState(
      scope: state.scope,
      totals: _repository.totals(state.scope),
    );
  }

  void confirm() {
    final result = state.result;
    if (result == null || result.verdict != EntryVerdict.ready) return;
    _show(_repository.admit(state.scope, result.guest!.ticketId));
  }

  /// 합성 권한 상실도 실제 확정과 같은 저장소 경로를 거친다.
  void revokePermission() {
    _repository.revokeOperator();
    final selected = state.result?.guest?.ticketId;
    _show(
      selected == null
          ? _repository.inspect(state.scope, 'demo-unit-1')
          : _repository.admit(state.scope, selected),
    );
  }

  void nextScan() {
    if (state.searching) {
      _showSearch(state.query);
      return;
    }
    state = EntryState(
      scope: state.scope,
      totals: _repository.totals(state.scope),
    );
  }

  void _show(EntryResult result) {
    if (state.searching) {
      _showSearch(state.query, result: result);
      return;
    }
    state = EntryState(
      scope: state.scope,
      totals: _repository.totals(state.scope),
      result: result,
    );
  }

  void _showSearch(String query, {EntryResult? result}) {
    final matches = _repository.search(state.scope, query);
    state = EntryState(
      scope: state.scope,
      totals: _repository.totals(state.scope),
      searching: true,
      query: matches == null ? '' : query,
      matches: matches ?? const [],
      result: matches == null ? const EntryResult(EntryVerdict.denied) : result,
    );
  }
}
