import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../data/repositories/booking_management_repository.dart';
import '../../models/live_booking.dart';
import '../providers/booking_management_providers.dart';
import 'live_ticket_page_view_model.dart';

final liveBookingSummaryProvider = FutureProvider.autoDispose
    .family<LiveBookingSummary, int>(
      (ref, concertId) =>
          ref.watch(bookingManagementRepositoryProvider).summary(concertId),
      retry: (_, _) => null,
      dependencies: [bookingManagementRepositoryProvider],
    );

final liveBookingProvider = NotifierProvider.autoDispose
    .family<LiveBookingViewModel, AsyncValue<LiveBookingRoster>, int>(
      LiveBookingViewModel.new,
      dependencies: [
        bookingManagementRepositoryProvider,
        liveBookingSummaryProvider,
        liveTicketPageProvider,
      ],
    );

/// null 필터는 전체 팀, id가 null인 선택지는 초대 팀을 고르지 않은 신청이다.
typedef LiveBookingBand = ({int? id, String label});

enum LiveBookingRevertReason {
  entered(LiveBookingRevertResult.entered),
  rejected(LiveBookingRevertResult.rejected),
  unknown(LiveBookingRevertResult.unknown),
  filterChanged(null);

  const LiveBookingRevertReason(this.rowResult);
  final LiveBookingRevertResult? rowResult;
}

class LiveBookingRevertFailure implements Exception {
  const LiveBookingRevertFailure(this.reason, this.completed, this.unattempted);

  final LiveBookingRevertReason reason;
  final int completed;
  final int unattempted;
}

/// 서버의 신청 상태와 별개로 마지막 확인 취소 요청의 결과만 기록한다.
enum LiveBookingRevertResult { entered, awaitingRefresh, rejected, unknown }

class LiveBookingRoster {
  LiveBookingRoster({
    required this.list,
    required this.filter,
    required this.free,
    required this.revertResults,
    required this.keyword,
    this.band,
    this.refreshing = false,
    this.phoneBookingId,
    this.phoneNumber,
    Object? resultKey,
  }) : resultKey = resultKey ?? Object();

  final LiveBookingList list;
  final LiveBookingFilter filter;
  final bool free;
  final Map<int, LiveBookingRevertResult> revertResults;
  final String keyword;
  final LiveBookingBand? band;

  /// 같은 화면을 갱신할 때는 기존 행을 유지하되, 명령과 연락처 조회는 새 권한을 기다린다.
  final bool refreshing;
  final int? phoneBookingId;
  final String? phoneNumber;

  // 위젯 키나 진단 출력에 검색어를 넣지 않고 같은 조회 결과를 식별한다.
  final Object resultKey;

  // 일반 팀원용 명단에는 숨긴 입금자명으로 검색 결과를 유추할 수 없게 한다.
  bool get showPaymentDetails => list.canManagePayment || list.canViewPhone;

  bool get searchByDepositor => !free && showPaymentDetails;

  bool get canManagePayment => !free && list.canManagePayment;

  bool canRevert(LiveBooking booking) {
    if (!canManagePayment || !booking.canRevert) return false;
    // 일반 거절·응답 유실은 재조회한 행에서 사용자가 직접 재시도할 수 있다.
    return switch (revertResults[booking.bookingId]) {
      LiveBookingRevertResult.entered ||
      LiveBookingRevertResult.awaitingRefresh => false,
      LiveBookingRevertResult.rejected ||
      LiveBookingRevertResult.unknown ||
      null => true,
    };
  }

  // counts는 공연 전체의 상태별 건수다. 칩과 명단은 같은 검색·팀 조건에서 계산한다.
  late final _groups = _groupBookings();

  Map<LiveBookingFilter, List<LiveBooking>> _groupBookings() {
    final groups = <LiveBookingFilter, List<LiveBooking>>{
      if (free)
        LiveBookingFilter.free: []
      else ...{
        LiveBookingFilter.online: [],
        LiveBookingFilter.onsite: [],
      },
      LiveBookingFilter.canceled: [],
      LiveBookingFilter.entered: [],
      LiveBookingFilter.all: [],
    };
    final search = keyword.toLowerCase();
    for (final booking in list.bookings) {
      if (band != null && booking.invitedBandId != band!.id) continue;
      final matches = searchByDepositor
          ? booking.matchesName(search)
          : booking.name.toLowerCase().contains(search);
      if (!matches) continue;
      groups[booking.group(free: free)]!.add(booking);
      groups[LiveBookingFilter.all]!.add(booking);
    }
    return groups;
  }

  Map<LiveBookingFilter, int> get counts =>
      _groups.map((key, rows) => MapEntry(key, rows.length));

  late final List<LiveBooking> visibleBookings = List.unmodifiable(
    _visibleBookings(),
  );

  Iterable<LiveBooking> _visibleBookings() {
    final rows = _groups[filter]!;
    if (filter != LiveBookingFilter.online &&
        filter != LiveBookingFilter.onsite) {
      return rows;
    }
    // 같은 우선순위 안에서는 서버 순서를 유지한다.
    return rows
        .where((b) => b.needsPaymentCheck)
        .followedBy(rows.where((b) => !b.needsPaymentCheck));
  }

  Iterable<LiveBookingBand> bandOptions(List<LiveBandAmount> amounts) sync* {
    final names = <int, String>{
      for (final booking in list.bookings)
        ?booking.invitedBandId:
            booking.invitedBandName ?? '밴드 #${booking.invitedBandId}',
      for (final amount in amounts) amount.bandId: amount.bandName,
    };
    final occurrences = <String, int>{};
    for (final name in names.values) {
      occurrences.update(name, (count) => count + 1, ifAbsent: () => 1);
    }
    yield (id: null, label: '초대 밴드 없음');
    for (final entry in names.entries) {
      final name = entry.value;
      yield (
        id: entry.key,
        label: occurrences[name] == 1 ? name : '$name (#${entry.key})',
      );
    }
    // 새로고침으로 마지막 신청이 사라져도 선택한 조건을 유지한다.
    if (band case final selected?
        when selected.id != null && !names.containsKey(selected.id)) {
      yield selected;
    }
  }

  LiveBookingRoster withPhone(int? id, String? number) => LiveBookingRoster(
    list: list,
    filter: filter,
    free: free,
    revertResults: revertResults,
    keyword: keyword,
    band: band,
    refreshing: refreshing,
    phoneBookingId: id,
    phoneNumber: number,
    resultKey: resultKey,
  );
}

class LiveBookingViewModel extends Notifier<AsyncValue<LiveBookingRoster>> {
  LiveBookingViewModel(this.concertId);
  final int concertId;

  late LiveBookingFilter _filter;
  late bool _free;
  String _keyword = '';
  LiveBookingBand? _band;
  int _listGeneration = 0;
  int _phoneGeneration = 0;
  bool _writing = false;
  final _revertResults = <int, LiveBookingRevertResult>{};

  @override
  AsyncValue<LiveBookingRoster> build() {
    final repository = ref.watch(bookingManagementRepositoryProvider);
    // 이미 조회한 페이지에서 첫 필터만 정한다. 이후 명단 갱신은 사용자가 고른 필터를 유지한다.
    final pageProvider = liveTicketPageProvider(concertId);
    final page = ref.exists(pageProvider)
        ? ref.read(pageProvider).asData?.value
        : null;
    _free = page != null && page.price == null;
    _filter = page == null
        ? LiveBookingFilter.all
        : _free
        ? LiveBookingFilter.free
        : LiveBookingFilter.online;
    _keyword = '';
    _band = null;
    _writing = false;
    _revertResults.clear();
    unawaited(_read(repository));
    return const AsyncLoading();
  }

  Future<void> _read(BookingManagementRepository repository) async {
    final owner = ref;
    final generation = ++_listGeneration;
    ++_phoneGeneration;
    try {
      final list = await repository.list(concertId);
      if (owner.mounted && generation == _listGeneration) {
        if (_revertResults.isNotEmpty) {
          final paid = {
            for (final booking in list.bookings)
              if (list.canManagePayment && booking.canRevert) booking.bookingId,
          };
          _revertResults.removeWhere((id, _) => !paid.contains(id));
        }
        _showList(list);
      }
    } catch (error, stack) {
      if (owner.mounted && generation == _listGeneration) {
        _discardIfDenied(error);
        state = AsyncError(error, stack);
      }
    }
  }

  void _showList(LiveBookingList list, {bool refreshing = false}) {
    state = AsyncData(
      LiveBookingRoster(
        list: list,
        filter: _filter,
        free: _free,
        revertResults: Map.unmodifiable(_revertResults),
        keyword: _keyword,
        band: _band,
        refreshing: refreshing,
      ),
    );
  }

  void search(String text) {
    _keyword = text.trim();
    _refilter();
  }

  void filter(LiveBookingFilter filter) {
    if (state.asData?.value.counts.containsKey(filter) != true) return;
    _filter = filter;
    _refilter();
  }

  void filterBand(LiveBookingBand? band) {
    _band = band;
    _refilter();
  }

  void _refilter() {
    final current = state.asData?.value;
    if (current == null) return;
    ++_phoneGeneration;
    _showList(current.list, refreshing: current.refreshing);
  }

  LiveBookingRoster? get _ready {
    final current = state.asData?.value;
    return current == null || current.refreshing ? null : current;
  }

  // 서버가 접근을 거부했거나 대상이 사라졌다면 재조회 대기 중에도 과거 명단을 숨긴다.
  void _discardIfDenied(Object? error) {
    if (error case ApiException(statusCode: 401 || 403 || 404)) {
      _keyword = '';
      _band = null;
      state = const AsyncLoading();
    }
  }

  void _beginRefresh() {
    final previous = state.asData?.value;
    if (previous == null) {
      state = const AsyncLoading();
    } else if (!previous.refreshing) {
      // 전체 전화번호·행 선택·펼침 상태는 새 조회를 시작할 때 폐기한다.
      _showList(previous.list, refreshing: true);
    }
  }

  Future<void> reload() {
    if (_writing) return Future.value();
    _beginRefresh();
    return _read(ref.read(bookingManagementRepositoryProvider));
  }

  Future<bool> confirm(Set<int> ids) {
    final current = _ready;
    if (current == null || ids.isEmpty) return Future.value(false);
    final eligible = {
      for (final booking in current.visibleBookings)
        if (booking.canConfirm) booking.bookingId,
    };
    if (!eligible.containsAll(ids)) return Future.value(false);
    return _mutate((repository) => repository.confirm(concertId, ids.toList()));
  }

  Future<bool> revert(int bookingId) => revertSelected({bookingId});

  Future<bool> revertSelected(Set<int> ids) {
    final current = _ready;
    if (current == null || ids.isEmpty) return Future.value(false);
    final eligible = {
      for (final booking in current.visibleBookings)
        if (current.canRevert(booking)) booking.bookingId,
    };
    if (!eligible.containsAll(ids)) return Future.value(false);
    final targets = ids.toList(growable: false);
    final owner = ref;
    return _mutate((repository) async {
      final scope = state.requireValue.resultKey;
      for (final (index, id) in targets.indexed) {
        if (!owner.mounted) return;
        if (state.asData?.value.resultKey != scope) {
          throw LiveBookingRevertFailure(
            LiveBookingRevertReason.filterChanged,
            index,
            targets.length - index,
          );
        }
        try {
          await repository.revertPayment(concertId, id);
          if (!owner.mounted) return;
          _revertResults[id] = LiveBookingRevertResult.awaitingRefresh;
        } catch (error) {
          if (!owner.mounted) return;
          _discardIfDenied(error);
          // 일부 입장은 명단에 PAID로 남아서 서버의 거절만으로 구분할 수 있다.
          final reason = switch (error) {
            ApiException(statusCode: 409, code: 'BOOKING_012') =>
              LiveBookingRevertReason.entered,
            ApiException(statusCode: 400 || 401 || 403 || 404 || 409) =>
              LiveBookingRevertReason.rejected,
            _ => LiveBookingRevertReason.unknown,
          };
          if (reason.rowResult case final result?) _revertResults[id] = result;
          throw LiveBookingRevertFailure(
            reason,
            index,
            targets.length - index - 1,
          );
        }
      }
    });
  }

  Future<bool> completeCancellation(int bookingId) {
    if (!_allows(bookingId, (booking) => booking.canCompleteCancellation)) {
      return Future.value(false);
    }
    return _mutate(
      (repository) => repository.completeCancellation(concertId, bookingId),
    );
  }

  bool _allows(int bookingId, bool Function(LiveBooking) allows) =>
      _ready?.visibleBookings.any(
        (booking) => booking.bookingId == bookingId && allows(booking),
      ) ??
      false;

  Future<bool> _mutate(
    Future<void> Function(BookingManagementRepository) command,
  ) async {
    if (_writing || _ready?.canManagePayment != true) {
      return false;
    }
    final owner = ref;
    final repository = owner.read(bookingManagementRepositoryProvider);
    final hold = owner.keepAlive();
    _writing = true;
    ++_phoneGeneration;
    ++_listGeneration;
    _beginRefresh();
    try {
      final result = await AsyncValue.guard(() => command(repository));
      if (!owner.mounted) return false;
      // 응답이 유실돼도 쓰기를 반복하지 않고 서버의 명단과 집계를 다시 확인한다.
      _discardIfDenied(result.error);
      owner.invalidate(liveBookingSummaryProvider(concertId));
      owner.invalidate(liveTicketPageProvider(concertId));
      // 재조회 중 외부 새로고침이 처리 결과를 앞지르지 않게 잠금을 유지한다.
      await _read(repository);
      if (!owner.mounted) return false;
      if (result case AsyncError(:final error, :final stackTrace)) {
        Error.throwWithStackTrace(error, stackTrace);
      }
      return true;
    } finally {
      if (owner.mounted) _writing = false;
      hold.close();
    }
  }

  Future<bool> revealPhone(int bookingId) async {
    final snapshot = _ready;
    if (snapshot == null ||
        !snapshot.list.canViewPhone ||
        !snapshot.visibleBookings.any((item) => item.bookingId == bookingId)) {
      return false;
    }
    final owner = ref;
    final repository = owner.read(bookingManagementRepositoryProvider);
    final generation = ++_phoneGeneration;
    state = AsyncData(snapshot.withPhone(null, null));
    try {
      final number = await repository.phone(concertId, bookingId);
      if (!owner.mounted || generation != _phoneGeneration) return false;
      state = AsyncData(snapshot.withPhone(bookingId, number));
      return true;
    } catch (error) {
      if (!owner.mounted || generation != _phoneGeneration) return false;
      _discardIfDenied(error);
      await reload();
      if (!owner.mounted) return false;
      rethrow;
    }
  }

  void hidePhone() {
    ++_phoneGeneration;
    final snapshot = state.asData?.value;
    if (snapshot?.phoneNumber != null) {
      state = AsyncData(snapshot!.withPhone(null, null));
    }
  }
}
