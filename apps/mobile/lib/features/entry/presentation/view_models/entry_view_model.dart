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
    ref.onDispose(_repository.listenChanges(scope, _refresh));
    return EntryState(scope: scope, totals: _repository.totals(scope));
  }

  void _refresh() {
    final previous = state;
    if (_repository.totals(previous.scope) == null) {
      // 새 공연/계정의 범위를 빌리지 않는다. 과거 선택과 검색어도 폐기한다.
      state = EntryState(
        scope: previous.scope,
        totals: null,
        searching: previous.searching,
        result: const EntryResult(EntryVerdict.denied),
      );
      return;
    }
    var result = previous.result;
    if (result?.guest case final guest?) {
      // 검색 결과의 다음 잔여 티켓으로 바꾸지 않고 선택한 ID를 다시 읽는다.
      final latest = _repository.inspect(previous.scope, guest.ticketId);
      result =
          result!.verdict == EntryVerdict.admitted &&
              latest.verdict == EntryVerdict.duplicate
          ? EntryResult(
              EntryVerdict.admitted,
              guest: latest.guest,
              enteredAt: latest.enteredAt,
            )
          : latest;
    }
    if (previous.searching) {
      _showSearch(previous.query, result: result);
    } else {
      state = EntryState(
        scope: previous.scope,
        totals: _repository.totals(previous.scope),
        result: result,
      );
    }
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

  void confirm([EntryResult? selection]) {
    final result = state.result;
    if (selection != null && !identical(selection, result)) return;
    if (result == null || result.verdict != EntryVerdict.ready) return;
    final ticketId = result.guest!.ticketId;
    final outcome = _repository.admit(state.scope, ticketId);
    // 동기 변경 통지 중 권한/선택이 폐기되면 과거 명령 결과로 복구하지 않는다.
    if (state.result?.guest?.ticketId != ticketId) return;
    _show(outcome);
  }

  /// DEV 조작도 외부 권한 변경과 같은 원장 통지 경로를 거친다.
  void revokePermission() {
    _repository.revokeOperator(state.scope);
    _show(const EntryResult(EntryVerdict.denied));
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
    if (_repository.totals(state.scope) == null) {
      _refresh();
      return;
    }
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
