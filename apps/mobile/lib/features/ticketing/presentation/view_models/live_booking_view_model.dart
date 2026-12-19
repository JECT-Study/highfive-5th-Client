import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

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

class LiveBookingRoster {
  LiveBookingRoster({
    required this.list,
    required this.status,
    required this.keyword,
    this.band,
    this.phoneBookingId,
    this.phoneNumber,
    Object? resultKey,
  }) : resultKey = resultKey ?? Object();

  final LiveBookingList list;
  final LiveBookingStatus? status;
  final String keyword;
  final LiveBookingBand? band;
  final int? phoneBookingId;
  final String? phoneNumber;

  // 위젯 키나 진단 출력에 검색어를 넣지 않고 같은 조회 결과를 식별한다.
  final Object resultKey;

  // 일반 팀원용 명단에는 숨긴 입금자명으로 검색 결과를 유추할 수 없게 한다.
  bool get showPaymentDetails => list.canManagePayment || list.canViewPhone;

  Iterable<LiveBooking> get visibleBookings {
    final search = keyword.toLowerCase();
    return list.bookings.where(
      (booking) =>
          (status == null || booking.status == status) &&
          (band == null || booking.invitedBandId == band!.id) &&
          (showPaymentDetails
              ? booking.matchesName(search)
              : booking.name.toLowerCase().contains(search)),
    );
  }

  Iterable<LiveBookingBand> get bandOptions sync* {
    final names = <int, String>{
      for (final booking in list.bookings)
        ?booking.invitedBandId:
            booking.invitedBandName ?? '밴드 #${booking.invitedBandId}',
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
    status: status,
    keyword: keyword,
    band: band,
    phoneBookingId: id,
    phoneNumber: number,
    resultKey: resultKey,
  );
}

class LiveBookingViewModel extends Notifier<AsyncValue<LiveBookingRoster>> {
  LiveBookingViewModel(this.concertId);
  final int concertId;

  LiveBookingStatus? _status;
  String _keyword = '';
  LiveBookingBand? _band;
  int _listGeneration = 0;
  int _phoneGeneration = 0;
  bool _writing = false;

  @override
  AsyncValue<LiveBookingRoster> build() {
    final repository = ref.watch(bookingManagementRepositoryProvider);
    // 이미 조회한 페이지에서 첫 필터만 정한다. 이후 명단 갱신은 사용자가 고른 필터를 유지한다.
    final pageProvider = liveTicketPageProvider(concertId);
    final page = ref.exists(pageProvider)
        ? ref.read(pageProvider).asData?.value
        : null;
    _status = page == null
        ? null
        : page.price == null
        ? LiveBookingStatus.paid
        : LiveBookingStatus.paymentPending;
    _keyword = '';
    _band = null;
    _writing = false;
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
        _showList(list);
      }
    } catch (error, stack) {
      if (owner.mounted && generation == _listGeneration) {
        state = AsyncError(error, stack);
      }
    }
  }

  void _showList(LiveBookingList list) {
    state = AsyncData(
      LiveBookingRoster(
        list: list,
        status: _status,
        keyword: _keyword,
        band: _band,
      ),
    );
  }

  void search(String text) {
    _keyword = text.trim();
    _refilter();
  }

  void filter(LiveBookingStatus? status) {
    _status = status;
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
    _showList(current.list);
  }

  Future<void> reload() {
    if (_writing) return Future.value();
    // 재조회하는 동안 이전 권한과 전체 번호를 표시하지 않는다.
    state = const AsyncLoading();
    return _read(ref.read(bookingManagementRepositoryProvider));
  }

  Future<bool> confirm(Set<int> ids) {
    final current = state.asData?.value;
    if (current == null || ids.isEmpty) return Future.value(false);
    final eligible = {
      for (final booking in current.visibleBookings)
        if (booking.canConfirm) booking.bookingId,
    };
    if (!eligible.containsAll(ids)) return Future.value(false);
    return _mutate((repository) => repository.confirm(concertId, ids.toList()));
  }

  Future<bool> revert(int bookingId) {
    if (!_allows(bookingId, (booking) => booking.canRevert)) {
      return Future.value(false);
    }
    return _mutate(
      (repository) => repository.revertPayment(concertId, bookingId),
    );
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
      state.asData?.value.visibleBookings.any(
        (booking) => booking.bookingId == bookingId && allows(booking),
      ) ??
      false;

  Future<bool> _mutate(
    Future<void> Function(BookingManagementRepository) command,
  ) async {
    if (_writing || state.asData?.value.list.canManagePayment != true) {
      return false;
    }
    final owner = ref;
    final repository = owner.read(bookingManagementRepositoryProvider);
    final hold = owner.keepAlive();
    _writing = true;
    ++_phoneGeneration;
    ++_listGeneration;
    state = const AsyncLoading();
    try {
      final result = await AsyncValue.guard(() => command(repository));
      if (!owner.mounted) return false;
      // 응답이 유실돼도 쓰기를 반복하지 않고 서버의 명단과 집계를 다시 확인한다.
      await _reloadAfterWrite(owner);
      if (!owner.mounted) return false;
      if (result case AsyncError(:final error, :final stackTrace)) {
        Error.throwWithStackTrace(error, stackTrace);
      }
      return true;
    } finally {
      hold.close();
    }
  }

  Future<void> _reloadAfterWrite(Ref owner) {
    _writing = false;
    owner.invalidate(liveBookingSummaryProvider(concertId));
    owner.invalidate(liveTicketPageProvider(concertId));
    return reload();
  }

  Future<bool> revealPhone(int bookingId) async {
    final snapshot = state.asData?.value;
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
    } catch (_) {
      if (!owner.mounted || generation != _phoneGeneration) return false;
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
