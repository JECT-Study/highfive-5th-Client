import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/synthetic_entry_repository.dart';
import '../../models/entry_ticket.dart';
import '../../models/onsite_application.dart';
import '../providers/entry_providers.dart';

final onsiteApplicationViewModelProvider =
    NotifierProvider.autoDispose<
      OnsiteApplicationViewModel,
      OnsiteApplicationState
    >(OnsiteApplicationViewModel.new, dependencies: [entryRepositoryProvider]);

class OnsiteApplicationState {
  const OnsiteApplicationState({
    required this.scope,
    required this.rows,
    required this.salesOpen,
    this.request,
    this.review,
    this.outcome,
  });

  final EntryScope scope;
  final List<EntryBooking>? rows;
  final bool? salesOpen;
  final OnsiteApplicationRequest? request;
  final SyntheticTransferReview? review;
  final OnsiteVerdict? outcome;
}

/// 현장 접수 → 모의 증빙 검토 → 입금 확인만 담당한다.
/// 입장은 EntryViewModel과 같은 원장의 기존 J171 명령에서 별도로 수행한다.
class OnsiteApplicationViewModel extends Notifier<OnsiteApplicationState> {
  late SyntheticEntryRepository _repository;
  bool _creatingPending = false;
  SyntheticTransferReview? _cancellingReview;

  @override
  OnsiteApplicationState build() {
    _repository = ref.watch(entryRepositoryProvider);
    final scope = _repository.scope;
    ref.onDispose(_repository.listenChanges(scope, _refresh));
    return OnsiteApplicationState(
      scope: scope,
      rows: _repository.onsiteApplications(scope),
      salesOpen: _repository.onsiteSalesOpen(scope),
    );
  }

  void _refresh() {
    final previous = state;
    final rows = _repository.onsiteApplications(previous.scope);
    final review = previous.review;
    final matches = rows?.where((row) => row.id == review?.bookingId);
    final reviewed = matches == null || matches.isEmpty ? null : matches.single;
    final keepReview =
        review != null && reviewed?.status == EntryBookingStatus.pending;
    if (!keepReview && review != null) {
      _repository.closeSyntheticTransfer(review);
    }
    final request = previous.request;
    if (rows == null && request != null) {
      _repository.closeOnsiteApplication(request);
    }
    var outcome = previous.outcome;
    if (rows == null) {
      outcome = OnsiteVerdict.denied;
    } else if (review != null && !keepReview) {
      outcome = reviewed?.status == EntryBookingStatus.confirmed
          ? OnsiteVerdict.confirmed
          : identical(review, _cancellingReview)
          ? OnsiteVerdict.cancelled
          : OnsiteVerdict.denied;
    }
    state = OnsiteApplicationState(
      scope: previous.scope,
      rows: rows,
      salesOpen: _repository.onsiteSalesOpen(previous.scope),
      request: rows == null ? null : previous.request,
      review: keepReview ? review : null,
      outcome: outcome,
    );
  }

  void openApplicationSheet() {
    if (state.request != null || state.review != null) return;
    final request = _repository.openOnsiteApplication(state.scope);
    state = OnsiteApplicationState(
      scope: state.scope,
      rows: _repository.onsiteApplications(state.scope),
      salesOpen: _repository.onsiteSalesOpen(state.scope),
      request: request,
      outcome: request == null
          ? (state.salesOpen == false
                ? OnsiteVerdict.closed
                : OnsiteVerdict.denied)
          : null,
    );
  }

  void closeApplicationSheet(OnsiteApplicationRequest request) {
    if (!identical(state.request, request)) return;
    _repository.closeOnsiteApplication(request);
    _settle();
  }

  void createPending(OnsiteApplicationRequest request) {
    if (_creatingPending || !identical(state.request, request)) return;
    // 통지 중 같은 접수가 재진입해도 바깥 명령만 최종 상태를 반영한다.
    late final OnsiteVerdict outcome;
    _creatingPending = true;
    try {
      outcome = _repository.createOnsiteApplication(request);
    } finally {
      _creatingPending = false;
    }
    _repository.closeOnsiteApplication(request);
    if (!identical(state.request, request)) return;
    _settle(outcome);
  }

  void reviewTransfer(String bookingId) {
    if (state.request != null || state.review != null) return;
    final review = _repository.reviewSyntheticTransfer(state.scope, bookingId);
    state = OnsiteApplicationState(
      scope: state.scope,
      rows: _repository.onsiteApplications(state.scope),
      salesOpen: _repository.onsiteSalesOpen(state.scope),
      review: review,
      outcome: review == null ? OnsiteVerdict.denied : null,
    );
  }

  void closeTransfer(SyntheticTransferReview review) {
    if (!identical(state.review, review)) return;
    _repository.closeSyntheticTransfer(review);
    _settle();
  }

  /// 표면을 떠날 때 임시 접수/검토 권한만 폐기한다. 접수된 원장 행은 유지한다.
  void discardDraft() {
    if (state.request case final request?) {
      _repository.closeOnsiteApplication(request);
    }
    if (state.review case final review?) {
      _repository.closeSyntheticTransfer(review);
    }
    _settle();
  }

  void confirmDeposit(SyntheticTransferReview review) {
    if (!identical(state.review, review)) return;
    final outcome = _repository.confirmOnsiteDeposit(review);
    _repository.closeSyntheticTransfer(review);
    if (!identical(state.review, review)) return;
    _settle(outcome);
  }

  void closeSales() => _repository.setOnsiteSalesOpen(state.scope, open: false);

  void revokePermission(SyntheticTransferReview review) {
    if (!identical(state.review, review)) return;
    _repository.revokeOperator(review.scope);
  }

  void cancelReviewedApplication(SyntheticTransferReview review) {
    if (_cancellingReview != null || !identical(state.review, review)) return;
    late final bool cancelled;
    _cancellingReview = review;
    try {
      cancelled = _repository.cancelReviewedApplication(review);
    } finally {
      _cancellingReview = null;
    }
    if (!identical(state.review, review)) return;
    if (!cancelled) {
      _refresh();
      if (!identical(state.review, review)) return;
    }
    _repository.closeSyntheticTransfer(review);
    _settle(cancelled ? OnsiteVerdict.cancelled : OnsiteVerdict.denied);
  }

  void _settle([OnsiteVerdict? outcome]) {
    final rows = _repository.onsiteApplications(state.scope);
    state = OnsiteApplicationState(
      scope: state.scope,
      rows: rows,
      salesOpen: _repository.onsiteSalesOpen(state.scope),
      outcome: rows == null ? OnsiteVerdict.denied : outcome,
    );
  }
}
