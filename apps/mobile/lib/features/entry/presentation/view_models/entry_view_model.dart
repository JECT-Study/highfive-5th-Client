import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/synthetic_entry_repository.dart';
import '../../models/entry_ticket.dart';
import '../providers/entry_providers.dart';

final entryViewModelProvider =
    NotifierProvider.autoDispose<EntryViewModel, EntryState>(
      EntryViewModel.new,
      dependencies: [entryRepositoryProvider],
    );

/// 조회 결과와 별개인 한 번의 명시적 선택. 같은 티켓을 다시 골라도 새 객체다.
class EntrySelection {
  EntrySelection(this.ticketId, {this.bookingId});

  final String ticketId;
  final String? bookingId;
}

class EntryState {
  const EntryState({
    required this.scope,
    required this.totals,
    this.result,
    this.selection,
    this.searching = false,
    this.query = '',
    this.matches = const [],
  });

  final EntryScope scope;
  final EntryTotals? totals;
  final EntryResult? result;
  final EntrySelection? selection;
  final bool searching;
  final String query;
  final List<EntrySearchRow> matches;
}

/// 메모리 명령은 동기적으로 완료된다. 카메라/서버 요청 또는 지연된 응답은 없다.
class EntryViewModel extends Notifier<EntryState> {
  late SyntheticEntryRepository _repository;
  EntrySelection? _confirmingSelection;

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
    if (previous.selection case final selection?) {
      // 검색 결과의 다음 잔여 티켓으로 바꾸지 않고 선택한 ID를 다시 읽는다.
      final latest = _repository.inspect(previous.scope, selection.ticketId);
      // 자체 명령의 중간 duplicate는 내보내지 않고 통지 후 최종 결과를 기다린다.
      // 취소/권한 상실은 이 분기를 지나 즉시 적용한다.
      if (identical(selection, _confirmingSelection) &&
          latest.verdict == EntryVerdict.duplicate) {
        return;
      }
      result =
          result?.verdict == EntryVerdict.admitted &&
              latest.verdict == EntryVerdict.duplicate
          ? EntryResult(
              EntryVerdict.admitted,
              guest: latest.guest,
              enteredAt: latest.enteredAt,
            )
          : latest;
    }
    if (previous.searching) {
      _showSearch(
        previous.query,
        result: result,
        selection: previous.selection,
      );
    } else {
      state = EntryState(
        scope: previous.scope,
        totals: _repository.totals(previous.scope),
        result: result,
        selection: previous.selection,
      );
    }
  }

  void scan(String ticketId) {
    if (state.searching || state.result != null) return;
    _show(
      _repository.inspect(state.scope, ticketId),
      selection: EntrySelection(ticketId),
    );
  }

  void openSearch() {
    if (state.result != null) return;
    _showSearch('');
  }

  void search(String query) {
    if (!state.searching) return;
    _showSearch(query);
  }

  /// 확인 목록에서 선택한 신청을 즉시 조회하되, 입장은 기존 confirm에서만 수행한다.
  void openBooking(String bookingId) {
    if (state.result != null) return;
    final result = _repository.inspectBooking(state.scope, bookingId);
    final guest = result.guest;
    _showSearch(
      guest?.booking.name ?? '',
      result: result,
      selection: guest == null
          ? null
          : EntrySelection(guest.ticketId, bookingId: bookingId),
    );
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
    final row = selected.single;
    _show(
      row.result,
      selection: EntrySelection(row.ticketId, bookingId: row.booking.id),
    );
  }

  void closeSearch() {
    state = EntryState(
      scope: state.scope,
      totals: _repository.totals(state.scope),
    );
  }

  void confirm([EntrySelection? selection]) {
    if (_confirmingSelection != null) return;
    final result = state.result;
    final currentSelection = state.selection;
    if (selection != null && !identical(selection, currentSelection)) return;
    if (result == null ||
        result.verdict != EntryVerdict.ready ||
        currentSelection == null) {
      return;
    }
    // 같은 선택의 표시 갱신은 허용하고, 입장 가능 여부는 최신 원장에서 재검사한다.
    late final EntryResult outcome;
    _confirmingSelection = currentSelection;
    try {
      outcome = _repository.admit(state.scope, currentSelection.ticketId);
    } finally {
      _confirmingSelection = null;
    }
    // 통지가 이미 취소/거절을 반영했다면 같은 결과를 다시 발행하지 않는다.
    // 다른 선택으로 바뀐 경우에도 과거 명령 결과로 복구하지 않는다.
    if (!identical(state.selection, currentSelection) ||
        state.result?.verdict != EntryVerdict.ready) {
      return;
    }
    _show(outcome, selection: currentSelection);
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

  void _show(EntryResult result, {EntrySelection? selection}) {
    if (_repository.totals(state.scope) == null) {
      _refresh();
      return;
    }
    if (state.searching) {
      _showSearch(state.query, result: result, selection: selection);
      return;
    }
    state = EntryState(
      scope: state.scope,
      totals: _repository.totals(state.scope),
      result: result,
      selection: selection,
    );
  }

  void _showSearch(
    String query, {
    EntryResult? result,
    EntrySelection? selection,
  }) {
    final matches = _repository.search(state.scope, query);
    state = EntryState(
      scope: state.scope,
      totals: _repository.totals(state.scope),
      searching: true,
      query: matches == null ? '' : query,
      matches: matches ?? const [],
      result: matches == null ? const EntryResult(EntryVerdict.denied) : result,
      selection: matches == null ? null : selection,
    );
  }
}
