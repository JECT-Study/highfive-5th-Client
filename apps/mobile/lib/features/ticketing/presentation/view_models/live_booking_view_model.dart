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

class LiveBookingRoster {
  const LiveBookingRoster({
    required this.list,
    required this.status,
    required this.keyword,
    this.phoneBookingId,
    this.phoneNumber,
  });

  final LiveBookingList list;
  final LiveBookingStatus? status;
  final String keyword;
  final int? phoneBookingId;
  final String? phoneNumber;

  LiveBookingRoster withPhone(int? id, String? number) => LiveBookingRoster(
    list: list,
    status: status,
    keyword: keyword,
    phoneBookingId: id,
    phoneNumber: number,
  );
}

class LiveBookingViewModel extends Notifier<AsyncValue<LiveBookingRoster>> {
  LiveBookingViewModel(this.concertId);
  final int concertId;

  LiveBookingStatus? _status;
  String _keyword = '';
  int _listGeneration = 0;
  int _phoneGeneration = 0;
  bool _writing = false;

  @override
  AsyncValue<LiveBookingRoster> build() {
    final repository = ref.watch(bookingManagementRepositoryProvider);
    _status = null;
    _keyword = '';
    _writing = false;
    unawaited(_read(repository));
    return const AsyncLoading();
  }

  Future<void> _read(BookingManagementRepository repository) async {
    final owner = ref;
    final generation = ++_listGeneration;
    ++_phoneGeneration;
    final status = _status;
    final keyword = _keyword;
    try {
      final list = await repository.list(
        concertId,
        status: status,
        keyword: keyword,
      );
      if (owner.mounted && generation == _listGeneration) {
        state = AsyncData(
          LiveBookingRoster(list: list, status: status, keyword: keyword),
        );
      }
    } catch (error, stack) {
      if (owner.mounted && generation == _listGeneration) {
        state = AsyncError(error, stack);
      }
    }
  }

  Future<void> search(String text) {
    _keyword = text.trim();
    return reload();
  }

  Future<void> filter(LiveBookingStatus? status) {
    _status = status;
    return reload();
  }

  Future<void> reload() {
    if (_writing) return Future.value();
    // 재조회하는 동안 이전 권한과 전체 번호를 표시하지 않는다.
    state = const AsyncLoading();
    return _read(ref.read(bookingManagementRepositoryProvider));
  }

  Future<bool> confirm(Set<int> ids) {
    final current = state.asData?.value.list;
    if (current == null || ids.isEmpty) return Future.value(false);
    final eligible = {
      for (final booking in current.bookings)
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
      state.asData?.value.list.bookings.any(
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
        !snapshot.list.bookings.any((item) => item.bookingId == bookingId)) {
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
