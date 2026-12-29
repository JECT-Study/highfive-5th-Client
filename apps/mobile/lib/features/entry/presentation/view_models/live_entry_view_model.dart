import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../data/repositories/live_entry_repository.dart';
import '../../models/live_entry.dart';
import '../providers/live_entry_providers.dart';

final liveEntryProvider = NotifierProvider.autoDispose
    .family<LiveEntryViewModel, LiveEntryState, int>(
      LiveEntryViewModel.new,
      dependencies: [liveEntryRepositoryProvider],
    );

class LiveEntryState {
  const LiveEntryState({
    this.status = const AsyncLoading(),
    this.results = const AsyncData([]),
    this.admission = const AsyncData(null),
    this.query = '',
    this.needsReconciliation = false,
    this.awaitingNextScan = false,
    this.canSearchByName = true,
  });

  final AsyncValue<LiveEntryStatus> status;
  final AsyncValue<List<LiveEntryGuest>> results;
  final AsyncValue<LiveEntryReceipt?> admission;
  final String query;
  final bool needsReconciliation;
  final bool awaitingNextScan;
  final bool canSearchByName;

  LiveEntryState copyWith({
    AsyncValue<LiveEntryStatus>? status,
    AsyncValue<List<LiveEntryGuest>>? results,
    AsyncValue<LiveEntryReceipt?>? admission,
    String? query,
    bool? needsReconciliation,
    bool? awaitingNextScan,
    bool? canSearchByName,
  }) => LiveEntryState(
    status: status ?? this.status,
    results: results ?? this.results,
    admission: admission ?? this.admission,
    query: query ?? this.query,
    needsReconciliation: needsReconciliation ?? this.needsReconciliation,
    awaitingNextScan: awaitingNextScan ?? this.awaitingNextScan,
    canSearchByName: canSearchByName ?? this.canSearchByName,
  );
}

class LiveEntryViewModel extends Notifier<LiveEntryState> {
  LiveEntryViewModel(this.concertId);

  final int concertId;
  int _statusGeneration = 0;
  int _searchGeneration = 0;
  int _commandGeneration = 0;
  bool _readingStatus = false;
  bool _reconciling = false;
  String? _lastScan;
  final _fullyEntered = <int>{};

  @override
  LiveEntryState build() {
    ref.watch(liveEntryRepositoryProvider);
    final scope = ref;
    ++_statusGeneration;
    ++_searchGeneration;
    ++_commandGeneration;
    _readingStatus = false;
    _reconciling = false;
    _lastScan = null;
    _fullyEntered.clear();
    scheduleMicrotask(() {
      if (scope.mounted) unawaited(refreshStatus());
    });
    return const LiveEntryState();
  }

  bool get _canWrite =>
      state.status.hasValue &&
      !state.admission.isLoading &&
      !state.needsReconciliation;

  Future<void> refreshStatus() async {
    if (_readingStatus) return;
    await _readStatus();
  }

  Future<bool> _readStatus() async {
    final scope = ref;
    final generation = ++_statusGeneration;
    _readingStatus = true;
    try {
      final result = await scope
          .read(liveEntryRepositoryProvider)
          .status(concertId);
      if (!scope.mounted || generation != _statusGeneration) return false;
      state = state.copyWith(status: AsyncData(result));
      return true;
    } catch (error, stack) {
      if (!scope.mounted || generation != _statusGeneration) return false;
      if (_accessLost(error)) {
        _deny(error, stack);
      } else {
        // 권한을 다시 확인하는 동안 목록과 검색어를 함께 비워 같은 이름도 다시 조회할 수 있게 한다.
        ++_searchGeneration;
        state = state.copyWith(
          status: AsyncError(error, stack),
          query: '',
          results: const AsyncData([]),
        );
      }
      return false;
    } finally {
      if (scope.mounted && generation == _statusGeneration) {
        _readingStatus = false;
      }
    }
  }

  Future<void> search(String query) async {
    if (!state.canSearchByName ||
        state.needsReconciliation ||
        state.admission.isLoading) {
      return;
    }
    await _search(query.trim());
  }

  Future<bool> _search(String query) async {
    final scope = ref;
    final generation = ++_searchGeneration;
    if (query.isEmpty) {
      state = state.copyWith(query: '', results: const AsyncData([]));
      return true;
    }
    if (!state.status.hasValue) return false;
    state = state.copyWith(query: query, results: const AsyncLoading());
    try {
      final rows = await scope
          .read(liveEntryRepositoryProvider)
          .search(concertId, query);
      if (!scope.mounted || generation != _searchGeneration) return false;
      final results = [
        for (final row in rows)
          if (_fullyEntered.contains(row.bookingId))
            row.withNoRemaining()
          else
            row,
      ];
      state = state.copyWith(results: AsyncData(results));
      return true;
    } catch (error, stack) {
      if (!scope.mounted || generation != _searchGeneration) return false;
      if (error is ApiException && error.statusCode == 403) {
        // 명단과 QR 입장의 권한을 따로 확인한다.
        state = state.copyWith(
          canSearchByName: false,
          query: '',
          results: const AsyncData([]),
          status: const AsyncLoading(),
        );
        return _readStatus();
      }
      if (_accessLost(error)) {
        _deny(error, stack);
      } else {
        state = state.copyWith(results: AsyncError(error, stack));
      }
      return false;
    }
  }

  /// 확인을 마쳐야 다음 QR 또는 명단 입장을 받을 수 있다.
  void dismissResult() {
    if (!_canWrite) return;
    _lastScan = null;
    state = state.copyWith(
      admission: const AsyncData(null),
      awaitingNextScan: false,
    );
  }

  Future<void> scan(String token) async {
    if (!_canWrite ||
        state.awaitingNextScan ||
        token.trim().isEmpty ||
        token == _lastScan) {
      return;
    }
    _lastScan = token;
    await _admit((repo) => repo.scan(concertId, token));
  }

  Future<void> enterBooking(
    int bookingId, {
    LiveEntryGuest? paymentCheckedFor,
  }) async {
    final guest = state.results.asData?.value
        .where((row) => row.bookingId == bookingId)
        .firstOrNull;
    // 확인한 명단 항목이 교체됐다면 같은 신청 번호라도 다시 확인한다.
    if (!_canWrite ||
        !state.canSearchByName ||
        guest == null ||
        !guest.canEnter ||
        (guest.requiresPaymentCheck && !identical(guest, paymentCheckedFor))) {
      return;
    }
    await _admit(
      (repo) => repo.enterBooking(concertId, bookingId),
      selectedBookingId: bookingId,
    );
  }

  Future<void> _admit(
    Future<LiveEntryReceipt> Function(LiveEntryRepository) send, {
    int? selectedBookingId,
  }) async {
    final scope = ref;
    final generation = ++_commandGeneration;
    bool current() => scope.mounted && generation == _commandGeneration;
    state = state.copyWith(admission: const AsyncLoading());
    LiveEntryReceipt receipt;
    try {
      receipt = await send(scope.read(liveEntryRepositoryProvider));
    } catch (error, stack) {
      if (!current()) return;
      if (_accessLost(error)) {
        _deny(error, stack);
        return;
      }
      if (_uncertain(error)) {
        // 응답 유실·5xx는 이미 한 명이 입장했을 수 있다. 명령을 자동 반복하지 않는다.
        state = state.copyWith(
          admission: AsyncError(error, stack),
          needsReconciliation: true,
        );
      } else {
        if (selectedBookingId != null &&
            error is ApiException &&
            error.code == 'ENTRY_005') {
          _fullyEntered.add(selectedBookingId);
        }
        // 다른 기기에서 이미 처리했을 수 있으므로 최신 조회를 받은 뒤 다음 명령을 허용한다.
        await _readLatest();
        if (current()) {
          state = state.copyWith(admission: AsyncError(error, stack));
        }
      }
      return;
    }
    if (!current()) return;
    if (receipt.guest.remainingCount == 0) {
      _fullyEntered.add(receipt.guest.bookingId);
    }
    // 재조회 실패도 성공한 입장을 취소하거나 재전송할 이유가 되지 않는다.
    await _readLatest();
    if (current()) state = state.copyWith(admission: AsyncData(receipt));
  }

  Future<bool> _readLatest() async {
    final scope = ref;
    // 현황 재조회가 실패해도 입장 전의 잔여 매수로 다시 선택할 수 없게 한다.
    ++_searchGeneration;
    state = state.copyWith(results: const AsyncData([]));
    final refreshed = await _readStatus();
    if (!scope.mounted || !refreshed) return false;
    return !state.canSearchByName || await _search(state.query);
  }

  /// 결과를 받지 못한 쓰기 이후, 다음 명령 전에 최신 현황과 검색 중인 명단을 다시 읽는다.
  Future<void> reconcile() async {
    if (!state.needsReconciliation || _reconciling) return;
    final scope = ref;
    final generation = _commandGeneration;
    _reconciling = true;
    try {
      final fresh = await _readLatest();
      if (scope.mounted && generation == _commandGeneration && fresh) {
        // 현황 조회만으로는 해당 QR이 처리됐는지 알 수 없다. 명시적으로
        // 다음 스캔을 누를 때까지 카메라와 동일 QR 재전송을 모두 막는다.
        state = state.copyWith(
          needsReconciliation: false,
          awaitingNextScan: _lastScan != null,
          admission: const AsyncData(null),
        );
      }
    } finally {
      if (scope.mounted && generation == _commandGeneration) {
        _reconciling = false;
      }
    }
  }

  bool _accessLost(Object error) =>
      error is ApiException &&
      (error.statusCode == 401 ||
          error.statusCode == 403 ||
          error.code == 'TICKET_001' ||
          error.code == 'CONCERT_001');

  bool _uncertain(Object error) =>
      error is! ApiException ||
      error.statusCode == null ||
      error.statusCode! >= 500 ||
      error.statusCode == 408;

  void _deny(Object error, StackTrace stack) {
    ++_commandGeneration;
    ++_statusGeneration;
    ++_searchGeneration;
    _readingStatus = false;
    _reconciling = false;
    _lastScan = null;
    _fullyEntered.clear();
    state = LiveEntryState(status: AsyncError(error, stack));
  }
}
