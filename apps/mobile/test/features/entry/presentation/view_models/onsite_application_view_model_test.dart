import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/data/repositories/synthetic_entry_repository.dart';
import 'package:highfive/features/entry/models/entry_ticket.dart';
import 'package:highfive/features/entry/models/onsite_application.dart';
import 'package:highfive/features/entry/presentation/providers/entry_providers.dart';
import 'package:highfive/features/entry/presentation/view_models/entry_view_model.dart';
import 'package:highfive/features/entry/presentation/view_models/onsite_application_view_model.dart';

void main() {
  late SyntheticEntryRepository repository;
  late ProviderContainer container;
  late OnsiteApplicationViewModel vm;
  void Function()? beforeVmRefresh;
  OnsiteApplicationState current() =>
      container.read(onsiteApplicationViewModelProvider);
  EntryState entry() => container.read(entryViewModelProvider);

  setUp(() {
    repository = SyntheticEntryRepository(
      clock: () => DateTime.utc(2026, 11, 28, 9, 30),
    );
    beforeVmRefresh = null;
    final stopEarly = repository.listenChanges(repository.scope, () {
      beforeVmRefresh?.call();
    });
    addTearDown(stopEarly);
    container = ProviderContainer(
      overrides: [entryRepositoryProvider.overrideWithValue(repository)],
    );
    final onsite = container.listen(
      onsiteApplicationViewModelProvider,
      (previous, next) {},
    );
    final admission = container.listen(
      entryViewModelProvider,
      (previous, next) {},
    );
    addTearDown(repository.dispose);
    addTearDown(container.dispose);
    addTearDown(onsite.close);
    addTearDown(admission.close);
    vm = container.read(onsiteApplicationViewModelProvider.notifier);
  });

  void createPending() {
    vm.openApplicationSheet();
    vm.createPending(current().request!);
  }

  for (final confirmDuringNotification in [false, true]) {
    test(
      '접수 통지 뒤 ${confirmDuringNotification ? 'confirmed' : 'pending'} 결과와 실제 집계를 표시한다',
      () {
        vm.openApplicationSheet();
        final request = current().request!;
        final scope = repository.scope;
        OnsiteVerdict? confirmation;
        beforeVmRefresh = () {
          beforeVmRefresh = null;
          if (!confirmDuringNotification) return;
          final id = repository.onsiteApplications(scope)!.single.id;
          final review = repository.reviewSyntheticTransfer(scope, id)!;
          confirmation = repository.confirmOnsiteDeposit(review);
          repository.closeSyntheticTransfer(review);
        };

        vm.createPending(request);
        vm.createPending(request);

        expect(
          current().outcome,
          confirmDuringNotification
              ? OnsiteVerdict.confirmed
              : OnsiteVerdict.pending,
        );
        expect(
          confirmation,
          confirmDuringNotification ? OnsiteVerdict.confirmed : isNull,
        );
        expect(current().scope, same(scope));
        expect(current().request, isNull);
        expect(current().review, isNull);
        expect(current().rows, hasLength(1));
        expect(
          current().rows!.single.status,
          confirmDuringNotification
              ? EntryBookingStatus.confirmed
              : EntryBookingStatus.pending,
        );
        expect(entry().totals!.entered, 0);
        expect(entry().totals!.confirmed, confirmDuringNotification ? 5 : 3);
      },
    );
  }

  for (final change in ['revoke', 'generation', 'band']) {
    test('$change 권한 통지에서 VM 갱신 전 재진입해도 신청을 취소하지 않는다', () {
      createPending();
      final id = current().rows!.single.id;
      vm.reviewTransfer(id);
      final review = current().review!;
      final originalScope = repository.scope;
      SyntheticTransferReview? reviewAtAttempt;
      beforeVmRefresh = () {
        beforeVmRefresh = null;
        reviewAtAttempt = current().review;
        vm.cancelReviewedApplication(review);
      };

      switch (change) {
        case 'revoke':
          repository.revokeOperator(originalScope);
        case 'generation':
          repository.activate('demo-concert', 'demo-operator');
        case 'band':
          repository.activate('demo-concert', 'demo-other-band');
      }

      expect(reviewAtAttempt, same(review));
      expect(current().review, isNull);
      expect(current().rows, isNull);
      expect(current().outcome, OnsiteVerdict.denied);
      final observer = repository.activate('demo-concert', 'demo-deposit-only');
      final row = repository.onsiteApplications(observer)!.single;
      expect(row.id, id);
      expect(row.status, EntryBookingStatus.pending);
      if (change != 'revoke') {
        final operator = repository.activate('demo-concert', 'demo-operator');
        expect(repository.totals(operator)!.confirmed, 3);
        expect(repository.totals(operator)!.entered, 0);
      }
    });
  }

  test('닫힌 시트와 오래된 검토의 콜백은 새 선택이나 신청을 변경하지 않는다', () {
    vm.openApplicationSheet();
    final oldRequest = current().request!;
    vm.closeApplicationSheet(oldRequest);
    vm.openApplicationSheet();
    final newRequest = current().request!;

    vm.closeApplicationSheet(oldRequest);
    vm.createPending(oldRequest);

    expect(current().request, same(newRequest));
    expect(current().rows, isEmpty);
    vm.createPending(newRequest);
    final id = current().rows!.single.id;
    vm.reviewTransfer(id);
    final oldReview = current().review!;
    vm.closeTransfer(oldReview);
    vm.reviewTransfer(id);
    final newReview = current().review!;
    vm.closeTransfer(oldReview);
    vm.confirmDeposit(oldReview);
    expect(current().review, same(newReview));
    expect(current().rows!.single.status, EntryBookingStatus.pending);
    expect(entry().totals!.confirmed, 3);
  });

  test('현장 확인은 J172 검색과 J173 현황에 전파되고 J171에서만 개별 입장한다', () {
    createPending();
    final id = current().rows!.single.id;
    final admission = container.read(entryViewModelProvider.notifier);
    admission.openSearch();
    admission.search('현장 합성 관객');
    expect(entry().matches.single.result.verdict, EntryVerdict.unpaid);
    vm.reviewTransfer(id);
    final review = current().review!;

    vm.confirmDeposit(review);
    vm.confirmDeposit(review);

    expect(current().outcome, OnsiteVerdict.confirmed);
    expect(entry().matches.single.result.verdict, EntryVerdict.ready);
    expect(entry().totals!.confirmed, 5);
    expect(entry().totals!.entered, 0);
    admission.selectBooking(id);
    final selection = entry().selection!;
    admission.confirm(selection);
    admission.confirm(selection);
    expect(entry().totals!.entered, 1);
    admission.nextScan();
    expect(entry().matches.single.remaining, 1);
  });

  for (final change in ['revoke', 'actor', 'cancel']) {
    test('$change 외부 변경은 열린 검토 상세를 즉시 폐기한다', () {
      createPending();
      final id = current().rows!.single.id;
      vm.reviewTransfer(id);
      final review = current().review!;
      switch (change) {
        case 'revoke':
          repository.revokeOperator(repository.scope);
        case 'actor':
          repository.activate('demo-concert', 'demo-viewer');
        case 'cancel':
          repository.cancelBooking(id);
      }

      expect(current().review, isNull);
      expect(current().request, isNull);
      expect(current().outcome, OnsiteVerdict.denied);
      expect(current().rows, change == 'cancel' ? isEmpty : isNull);
      vm.confirmDeposit(review);
      expect(current().outcome, OnsiteVerdict.denied);
      if (change == 'cancel') {
        expect(entry().totals!.confirmed, 3);
        expect(entry().totals!.entered, 0);
      } else {
        expect(entry().totals, isNull);
      }
    });
  }

  test('입금 통지 중 권한 회수는 성공 화면이나 상세로 복구되지 않는다', () {
    createPending();
    vm.reviewTransfer(current().rows!.single.id);
    final review = current().review!;
    final stop = repository.listenChanges(repository.scope, () {
      repository.revokeOperator(repository.scope);
    });
    addTearDown(stop);

    vm.confirmDeposit(review);

    expect(current().rows, isNull);
    expect(current().review, isNull);
    expect(current().outcome, OnsiteVerdict.denied);
    expect(entry().totals, isNull);
  });

  test('접수 통지 중 새로 열린 시트를 과거 명령 결과로 닫지 않는다', () {
    vm.openApplicationSheet();
    final request = current().request!;
    final stop = repository.listenChanges(repository.scope, () {
      vm.closeApplicationSheet(request);
      vm.openApplicationSheet();
    });
    addTearDown(stop);

    vm.createPending(request);

    expect(current().request, isNotNull);
    expect(current().request, isNot(same(request)));
    expect(current().outcome, isNull);
    expect(current().rows, hasLength(1));
  });

  test('입금 통지 중 다른 신청을 검토하면 이전 결과로 새 검토를 지우지 않는다', () {
    createPending();
    createPending();
    final ids = current().rows!.map((row) => row.id).toList();
    vm.reviewTransfer(ids.first);
    final review = current().review!;
    final stop = repository.listenChanges(repository.scope, () {
      vm.closeTransfer(review);
      vm.reviewTransfer(ids.last);
    });
    addTearDown(stop);

    vm.confirmDeposit(review);

    expect(current().review!.bookingId, ids.last);
    expect(current().outcome, isNull);
    expect(current().rows!.last.status, EntryBookingStatus.pending);
    expect(entry().totals!.confirmed, 5);
    expect(entry().totals!.entered, 0);
  });
}
