import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/data/repositories/synthetic_entry_repository.dart';
import 'package:highfive/features/entry/models/entry_ticket.dart';
import 'package:highfive/features/entry/models/onsite_application.dart';

void main() {
  late SyntheticEntryRepository repository;
  late EntryScope scope;

  setUp(() {
    repository = SyntheticEntryRepository(
      clock: () => DateTime.utc(2026, 11, 28, 9, 30),
    );
    scope = repository.scope;
    addTearDown(repository.dispose);
  });

  String pending() {
    final request = repository.openOnsiteApplication(scope)!;
    repository.createOnsiteApplication(request);
    repository.closeOnsiteApplication(request);
    return repository.onsiteApplications(scope)!.last.id;
  }

  (int, int) totals() {
    final current = repository.totals(scope)!;
    return (current.entered, current.confirmed);
  }

  test('표식 열기와 닫기는 신청·입금·입장 수를 바꾸지 않는다', () {
    final request = repository.openOnsiteApplication(scope)!;
    repository.closeOnsiteApplication(request);

    expect(repository.onsiteApplications(scope), isEmpty);
    expect(totals(), (0, 3));
    expect(repository.createOnsiteApplication(request), OnsiteVerdict.denied);
  });

  test('발급한 현재 검토로 대기 신청만 한 번 취소한다', () {
    final id = pending();
    final review = repository.reviewSyntheticTransfer(scope, id)!;

    expect(repository.cancelReviewedApplication(review), isTrue);
    expect(repository.cancelReviewedApplication(review), isFalse);

    expect(repository.onsiteApplications(scope), isEmpty);
    expect(
      repository.inspectBooking(scope, id).verdict,
      EntryVerdict.cancelled,
    );
    expect(totals(), (0, 3));
  });

  test('위조·다른 원장·닫힌 검토와 이미 확인된 신청은 취소하지 않는다', () {
    final id = pending();
    final review = repository.reviewSyntheticTransfer(scope, id)!;
    expect(
      repository.cancelReviewedApplication(SyntheticTransferReview(scope, id)),
      isFalse,
    );
    expect(
      repository.cancelReviewedApplication(
        SyntheticTransferReview(scope, 'demo-booking-pending'),
      ),
      isFalse,
    );
    final other = SyntheticEntryRepository(clock: repository.clock);
    addTearDown(other.dispose);
    other.createOnsiteApplication(other.openOnsiteApplication(other.scope)!);
    final otherReview = other.reviewSyntheticTransfer(other.scope, id)!;
    expect(repository.cancelReviewedApplication(otherReview), isFalse);
    repository.closeSyntheticTransfer(review);
    expect(repository.cancelReviewedApplication(review), isFalse);
    expect(
      repository.onsiteApplications(scope)!.single.status,
      EntryBookingStatus.pending,
    );

    final confirmedReview = repository.reviewSyntheticTransfer(scope, id)!;
    repository.confirmOnsiteDeposit(confirmedReview);

    expect(repository.cancelReviewedApplication(confirmedReview), isFalse);
    expect(
      repository.onsiteApplications(scope)!.single.status,
      EntryBookingStatus.confirmed,
    );
    expect(totals(), (0, 5));
    expect(
      repository.inspect(scope, 'demo-pending').verdict,
      EntryVerdict.unpaid,
    );
  });

  test('같은 접수 의도를 재진입 호출해도 현장 대기 2매 한 건만 만든다', () {
    final request = repository.openOnsiteApplication(scope)!;
    final stop = repository.listenChanges(scope, () {
      repository.createOnsiteApplication(request);
    });
    addTearDown(stop);

    expect(repository.createOnsiteApplication(request), OnsiteVerdict.pending);
    expect(repository.createOnsiteApplication(request), OnsiteVerdict.pending);

    final booking = repository.onsiteApplications(scope)!.single;
    expect(booking.channel, EntryBookingChannel.onsite);
    expect(booking.status, EntryBookingStatus.pending);
    final row = repository.search(scope, '현장 합성 관객')!.single;
    expect(row.quantity, 2);
    expect(row.remaining, 2);
    expect(repository.admit(scope, row.ticketId).verdict, EntryVerdict.unpaid);
    expect(totals(), (0, 3));
  });

  test('접수 통지 중 입금 확인되면 최신 confirmed를 반환하고 중복 집계하지 않는다', () {
    final request = repository.openOnsiteApplication(scope)!;
    OnsiteVerdict? confirmation;
    final stop = repository.listenChanges(scope, () {
      final row = repository.onsiteApplications(scope)!.single;
      if (row.status != EntryBookingStatus.pending) return;
      final review = repository.reviewSyntheticTransfer(scope, row.id)!;
      confirmation = repository.confirmOnsiteDeposit(review);
      repository.closeSyntheticTransfer(review);
    });
    addTearDown(stop);

    final result = repository.createOnsiteApplication(request);

    expect(confirmation, OnsiteVerdict.confirmed);
    expect(result, OnsiteVerdict.confirmed);
    expect(
      repository.createOnsiteApplication(request),
      OnsiteVerdict.confirmed,
    );
    expect(repository.onsiteApplications(scope), hasLength(1));
    expect(
      repository.onsiteApplications(scope)!.single.status,
      EntryBookingStatus.confirmed,
    );
    expect(totals(), (0, 5));
  });

  test('증빙 검토와 취소는 입금을 확정하지 않으며 과거 증빙은 사용할 수 없다', () {
    final id = pending();
    final review = repository.reviewSyntheticTransfer(scope, id)!;

    repository.closeSyntheticTransfer(review);

    expect(repository.confirmOnsiteDeposit(review), OnsiteVerdict.denied);
    expect(
      repository.onsiteApplications(scope)!.single.status,
      EntryBookingStatus.pending,
    );
    expect(totals(), (0, 3));
  });

  test('입금 재확인은 2매를 한 번만 더하고 개별 입장 재시도는 한 매만 소비한다', () {
    final id = pending();
    final review = repository.reviewSyntheticTransfer(scope, id)!;

    expect(repository.confirmOnsiteDeposit(review), OnsiteVerdict.confirmed);
    expect(repository.confirmOnsiteDeposit(review), OnsiteVerdict.confirmed);
    expect(totals(), (0, 5));
    final row = repository.search(scope, '현장 합성 관객')!.single;
    expect(
      repository.admit(scope, row.ticketId).verdict,
      EntryVerdict.admitted,
    );
    final first = repository.inspect(scope, row.ticketId).enteredAt;
    expect(
      repository.admit(scope, row.ticketId).verdict,
      EntryVerdict.duplicate,
    );
    expect(repository.inspect(scope, row.ticketId).enteredAt, first);
    expect(totals(), (1, 5));
    final remaining = repository.search(scope, '현장 합성 관객')!.single;
    expect(remaining.remaining, 1);
    expect(remaining.ticketId, isNot(row.ticketId));
  });

  test('마감은 열린 시트의 신규 접수를 막고 기존 입금 확인과 입장은 유지한다', () {
    final id = pending();
    final request = repository.openOnsiteApplication(scope)!;
    final review = repository.reviewSyntheticTransfer(scope, id)!;
    repository.setOnsiteSalesOpen(scope, open: false);

    expect(repository.createOnsiteApplication(request), OnsiteVerdict.closed);
    expect(repository.openOnsiteApplication(scope), isNull);
    expect(repository.confirmOnsiteDeposit(review), OnsiteVerdict.confirmed);
    final row = repository.search(scope, '현장 합성 관객')!.single;
    expect(
      repository.admit(scope, row.ticketId).verdict,
      EntryVerdict.admitted,
    );
    expect(repository.onsiteApplications(scope), hasLength(1));
    expect(totals(), (1, 5));
  });

  test('온라인 대기 신청은 모의 현장 증빙 대상으로 사용할 수 없다', () {
    expect(
      repository.reviewSyntheticTransfer(scope, 'demo-booking-pending'),
      isNull,
    );
    expect(
      repository.confirmOnsiteDeposit(
        SyntheticTransferReview(scope, 'demo-booking-pending'),
      ),
      OnsiteVerdict.denied,
    );
    expect(
      repository.inspect(scope, 'demo-pending').verdict,
      EntryVerdict.unpaid,
    );
    expect(totals(), (0, 3));
  });

  for (final change in ['band', 'concert', 'actor', 'same-actor', 'revoke']) {
    test('$change 변경은 과거 시트·증빙과 상세 조회를 즉시 거절한다', () {
      final id = pending();
      final request = repository.openOnsiteApplication(scope)!;
      final review = repository.reviewSyntheticTransfer(scope, id)!;
      switch (change) {
        case 'band':
          repository.activate('demo-concert', 'demo-other-band');
        case 'concert':
          repository.activate('demo-other-concert', 'demo-operator');
        case 'actor':
          repository.activate('demo-concert', 'demo-viewer');
        case 'same-actor':
          repository.activate('demo-concert', 'demo-operator');
        case 'revoke':
          repository.revokeOperator(scope);
      }

      expect(repository.createOnsiteApplication(request), OnsiteVerdict.denied);
      expect(repository.confirmOnsiteDeposit(review), OnsiteVerdict.denied);
      expect(repository.onsiteApplications(scope), isNull);
      expect(repository.search(scope, '현장'), isNull);
      final current = repository.scope;
      if (change == 'band') {
        expect(repository.onsiteApplications(current), isEmpty);
        expect(repository.reviewSyntheticTransfer(current, id), isNull);
      }
      if (change != 'revoke') {
        final restored = repository.activate('demo-concert', 'demo-operator');
        expect(
          repository.onsiteApplications(restored)!.single.status,
          EntryBookingStatus.pending,
        );
        expect(repository.totals(restored)!.confirmed, 3);
      }
    });
  }

  test('취소한 신청의 오래된 증빙과 접수 재시도는 입금·입장을 만들지 않는다', () {
    final request = repository.openOnsiteApplication(scope)!;
    repository.createOnsiteApplication(request);
    final row = repository.search(scope, '현장')!.single;
    final review = repository.reviewSyntheticTransfer(scope, row.booking.id)!;
    repository.cancelBooking(row.booking.id);

    expect(repository.confirmOnsiteDeposit(review), OnsiteVerdict.denied);
    expect(repository.createOnsiteApplication(request), OnsiteVerdict.denied);
    expect(
      repository.admit(scope, row.ticketId).verdict,
      EntryVerdict.cancelled,
    );
    expect(repository.onsiteApplications(scope), isEmpty);
    expect(totals(), (0, 3));
  });

  test('현장 입금 담당은 확인할 수 있어도 입장 권한을 얻지 않는다', () {
    scope = repository.activate('demo-concert', 'demo-deposit-only');
    final id = pending();
    final review = repository.reviewSyntheticTransfer(scope, id)!;
    expect(repository.confirmOnsiteDeposit(review), OnsiteVerdict.confirmed);
    expect(repository.search(scope, '현장'), isNull);
    expect(repository.admit(scope, '$id-unit-1').verdict, EntryVerdict.denied);

    scope = repository.activate('demo-concert', 'demo-operator');
    expect(totals(), (0, 5));
    expect(repository.inspect(scope, '$id-unit-1').verdict, EntryVerdict.ready);
  });

  test('다른 원장과 위조 객체와 폐기한 원장의 명령은 사용할 수 없다', () {
    final request = repository.openOnsiteApplication(scope)!;
    final id = pending();
    final review = repository.reviewSyntheticTransfer(scope, id)!;
    final other = SyntheticEntryRepository(clock: repository.clock);
    addTearDown(other.dispose);
    expect(other.createOnsiteApplication(request), OnsiteVerdict.denied);
    expect(other.confirmOnsiteDeposit(review), OnsiteVerdict.denied);
    expect(
      repository.createOnsiteApplication(OnsiteApplicationRequest(scope)),
      OnsiteVerdict.denied,
    );
    expect(
      repository.confirmOnsiteDeposit(SyntheticTransferReview(scope, id)),
      OnsiteVerdict.denied,
    );

    repository.dispose();
    expect(repository.createOnsiteApplication(request), OnsiteVerdict.denied);
    expect(repository.confirmOnsiteDeposit(review), OnsiteVerdict.denied);
    expect(repository.onsiteApplications(scope), isNull);
  });
}
