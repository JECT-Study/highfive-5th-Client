import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/data/repositories/synthetic_entry_repository.dart';
import 'package:highfive/features/entry/models/entry_ticket.dart';

void main() {
  late DateTime now;
  late SyntheticEntryRepository repository;
  late EntryScope scope;

  setUp(() {
    now = DateTime.utc(2026, 11, 28, 9, 30);
    repository = SyntheticEntryRepository(clock: () => now);
    scope = repository.scope;
  });

  tearDown(() => repository.dispose());

  test('같은 콜백의 각 구독은 독립적이고 과거 해제는 새 구독을 지우지 않는다', () {
    var notifications = 0;
    void listener() => notifications++;
    final stopOld = repository.listenChanges(scope, listener);
    final stopNew = repository.listenChanges(scope, listener);
    addTearDown(stopOld);
    addTearDown(stopNew);
    repository.cancelBooking('demo-booking-pending');
    expect(notifications, 2);

    stopOld();
    repository.admit(scope, 'demo-unit-1');
    stopOld();
    repository.admit(scope, 'demo-unit-2');
    expect(notifications, 4);

    stopNew();
    repository.cancelBooking('demo-booking-pair');
    expect(notifications, 4);
  });

  for (final change in ['revoke', 'dispose']) {
    test('$change 통지의 첫 콜백 실패는 뒤 구독의 권한 폐기를 막거나 원본 예외를 보고하지 않는다', () async {
      final reports = <FlutterErrorDetails>[];
      final previousHandler = FlutterError.onError;
      FlutterError.onError = reports.add;
      addTearDown(() => FlutterError.onError = previousHandler);
      final stopFailing = repository.listenChanges(scope, () {
        throw StateError('private-callback-payload');
      });
      addTearDown(stopFailing);
      final observed = <EntryTotals?>[];
      final stopRemaining = repository.listenChanges(
        scope,
        () => observed.add(repository.totals(scope)),
      );
      addTearDown(stopRemaining);

      expect(() {
        if (change == 'dispose') {
          repository.dispose();
        } else {
          repository.revokeOperator(scope);
        }
      }, returnsNormally);
      stopFailing();

      expect(observed, [null]);
      expect(
        repository.inspect(scope, 'demo-unit-1').verdict,
        EntryVerdict.denied,
      );
      repository.cancelBooking('demo-booking-pair');
      expect(observed, [null]);
      await Future<void>.value();
      expect(reports, hasLength(1));
      expect(reports.single.library, 'entry');
      expect(
        reports.single.exceptionAsString(),
        isNot(contains('private-callback-payload')),
      );
      expect(reports.single.stack, isNull);
      expect(reports.single.informationCollector, isNull);
    });
  }

  test('오류 보고 핸들러가 실패해도 이미 기록한 입장의 반환은 성공이고 재시도는 중복이다', () async {
    final previousHandler = FlutterError.onError;
    final reported = <FlutterErrorDetails>[];
    final reporterFailure = StateError('reporter failed');
    FlutterError.onError = (details) {
      reported.add(details);
      throw reporterFailure;
    };
    addTearDown(() => FlutterError.onError = previousHandler);
    final stop = repository.listenChanges(scope, () {
      throw StateError('private-callback-payload');
    });
    addTearDown(stop);
    final reportingFailed = Completer<Object>();
    late EntryResult result;

    runZonedGuarded<void>(
      () {
        result = repository.admit(scope, 'demo-unit-1');
      },
      (error, _) {
        reportingFailed.complete(error);
      },
    );
    stop();

    expect(result.verdict, EntryVerdict.admitted);
    expect(result.guest!.remaining, 1);
    expect(repository.totals(scope)!.entered, 1);
    expect(
      repository.admit(scope, 'demo-unit-1').verdict,
      EntryVerdict.duplicate,
    );
    expect(
      await reportingFailed.future.timeout(const Duration(seconds: 5)),
      same(reporterFailure),
    );
    expect(reported, hasLength(1));
    expect(
      reported.single.exceptionAsString(),
      isNot(contains('private-callback-payload')),
    );
  });

  test('입장 통지에서 다른 티켓도 입장하면 반환 상세는 최신 잔여와 최초 시각을 담는다', () {
    late void Function() stop;
    stop = repository.listenChanges(scope, () {
      stop();
      now = now.add(const Duration(minutes: 1));
      repository.admit(scope, 'demo-unit-2');
    });
    addTearDown(stop);

    final result = repository.admit(scope, 'demo-unit-1');

    expect(result.verdict, EntryVerdict.admitted);
    expect(result.guest!.ticketId, 'demo-unit-1');
    expect(result.guest!.remaining, 0);
    expect(result.enteredAt, DateTime.utc(2026, 11, 28, 9, 30));
    expect(repository.totals(scope)!.entered, 2);
    expect(
      repository.admit(scope, 'demo-unit-1').verdict,
      EntryVerdict.duplicate,
    );
  });

  for (final change in ['revoke', 'scope', 'cancel', 'dispose']) {
    test('입장 통지 중 $change 변경은 반환 결과에서도 과거 관객 상세를 제거한다', () {
      late void Function() stop;
      stop = repository.listenChanges(scope, () {
        stop();
        switch (change) {
          case 'revoke':
            repository.revokeOperator(scope);
          case 'scope':
            repository.activate('demo-concert', 'demo-operator');
          case 'cancel':
            repository.cancelBooking('demo-booking-pair');
          case 'dispose':
            repository.dispose();
        }
      });
      addTearDown(stop);

      final result = repository.admit(scope, 'demo-unit-1');

      expect(
        result.verdict,
        change == 'cancel' ? EntryVerdict.cancelled : EntryVerdict.denied,
      );
      expect(result.guest, isNull);
      expect(result.enteredAt, isNull);
    });
  }

  test('회수된 현재 범위는 권한 통지 후 같은 공연의 취소 통지를 받지 않는다', () {
    var notifications = 0;
    final stop = repository.listenChanges(scope, () => notifications++);
    addTearDown(stop);
    repository.revokeOperator(scope);
    expect(notifications, 1);

    repository.cancelBooking('demo-booking-pair');
    repository.cancelBooking('demo-booking-confirmed');

    expect(notifications, 1);
    expect(repository.totals(scope), isNull);
  });

  test('실제 입장과 취소만 현재 공연 구독에 통지하고 조회와 재시도는 통지하지 않는다', () {
    final observed = <(int, int)>[];
    final stop = repository.listenChanges(scope, () {
      final totals = repository.totals(scope)!;
      observed.add((totals.entered, totals.confirmed));
    });
    addTearDown(stop);

    repository.inspect(scope, 'demo-unit-1');
    repository.search(scope, '가상');
    repository.totals(scope);
    repository.admit(scope, 'demo-other');
    repository.admit(scope, 'demo-pending');
    repository.admit(scope, 'demo-cancelled');
    repository.cancelBooking('demo-booking-other');
    repository.cancelBooking('missing');
    expect(observed, isEmpty);

    repository.admit(scope, 'demo-unit-1');
    repository.admit(scope, 'demo-unit-1');
    repository.cancelBooking('demo-booking-pair');
    repository.cancelBooking('demo-booking-pair');
    expect(observed, [(1, 3), (0, 1)]);

    stop();
    repository.cancelBooking('demo-booking-confirmed');
    expect(observed, [(1, 3), (0, 1)]);
    expect(repository.totals(scope)!.progress, 0);
    expect(repository.totals(scope)!.confirmed, 0);
  });

  test('집계는 신청 건수나 잔여가 아니라 확인된 각 티켓이며 0부터 전체까지 계산한다', () {
    now = DateTime.utc(2026, 11, 28, 7);
    expect(repository.totals(scope)!.progress, 0);
    repository.admit(scope, 'demo-unit-1');
    expect(repository.totals(scope)!.progress, closeTo(1 / 3, 0.0001));
    repository.admit(scope, 'demo-unit-2');
    repository.admit(scope, 'demo-expired');
    expect(repository.totals(scope)!.entered, 3);
    expect(repository.totals(scope)!.confirmed, 3);
    expect(repository.totals(scope)!.progress, 1);
    repository.cancelBooking('demo-booking-pair');
    repository.cancelBooking('demo-booking-confirmed');
    expect(repository.totals(scope)!.entered, 0);
    expect(repository.totals(scope)!.confirmed, 0);
    expect(repository.totals(scope)!.progress.isFinite, isTrue);
    expect(repository.totals(scope)!.progress, 0);
  });

  test('권한 변경은 과거 범위를 무효화하며 새 범위의 쓰기는 과거 구독에 통지하지 않는다', () {
    final observed = <EntryTotals?>[];
    repository.listenChanges(
      scope,
      () => observed.add(repository.totals(scope)),
    );
    final fresh = repository.activate('demo-concert', 'demo-operator');
    expect(observed, [null]);
    repository.admit(fresh, 'demo-unit-1');
    expect(observed, [null]);

    final current = <EntryTotals?>[];
    final stop = repository.listenChanges(
      fresh,
      () => current.add(repository.totals(fresh)),
    );
    repository.revokeOperator(scope);
    expect(current, isEmpty);
    repository.revokeOperator(fresh);
    repository.revokeOperator(fresh);
    expect(current, [null]);
    stop();
  });

  test('폐기는 살아 있는 구독에 거절을 한 번 알리고 이후 명령은 통지하지 않는다', () {
    final observed = <EntryTotals?>[];
    repository.listenChanges(
      scope,
      () => observed.add(repository.totals(scope)),
    );
    repository.dispose();
    repository.dispose();
    repository.activate('demo-concert', 'demo-operator');
    repository.cancelBooking('demo-booking-pair');
    repository.admit(scope, 'demo-unit-1');
    expect(observed, [null]);
  });

  test('빈 이름은 명단을 노출하지 않고 결과 건수는 신청 수이며 가짜 뒷자리는 고유하다', () {
    expect(repository.search(scope, '   '), isEmpty);
    expect(repository.search(scope, '없는 가명'), isEmpty);
    final single = repository.search(scope, '입금 대기')!;
    expect(single.single.booking.id, 'demo-booking-pending');
    expect(single.single.result.verdict, EntryVerdict.unpaid);

    final sameName = repository.search(scope, '  가상 관객  ')!;
    expect(sameName.map((row) => row.booking.id), [
      'demo-booking-pair',
      'demo-booking-confirmed',
    ]);
    expect(sameName.map((row) => row.booking.phoneSuffix), ['0001', '0002']);
    expect(sameName.map((row) => row.quantity), [2, 1]);
    expect(sameName.map((row) => row.remaining), [2, 1]);
    expect(sameName.map((row) => row.result.verdict), [
      EntryVerdict.ready,
      EntryVerdict.expired,
    ]);
    expect(
      repository.search(scope, '취소')!.single.result.verdict,
      EntryVerdict.cancelled,
    );
    expect(repository.search(scope, '다른 공연'), isEmpty);
    expect(repository.totals(scope)!.entered, 0);
    expect(repository.totals(scope)!.confirmed, 3);
  });

  test('검색은 오래된 범위와 권한 상실을 빈 결과와 구별하고 명단을 주지 않는다', () {
    final fresh = repository.activate('demo-concert', 'demo-operator');
    expect(repository.search(scope, '가상'), isNull);
    expect(repository.search(fresh, '가상')!.length, 2);

    repository.revokeOperator(fresh);

    expect(repository.search(fresh, ''), isNull);
    expect(repository.search(fresh, '가상'), isNull);
  });

  test('조회는 입장 수와 잔여를 바꾸지 않는다', () {
    final result = repository.inspect(scope, 'demo-unit-1');

    expect(result.verdict, EntryVerdict.ready);
    expect(result.guest!.quantity, 2);
    expect(result.guest!.remaining, 2);
    expect(repository.totals(scope)!.entered, 0);
    // 확인된 합성 2매와 만료 사례 1매. 입금 대기/취소/다른 공연은 제외.
    expect(repository.totals(scope)!.confirmed, 3);
  });

  test('같은 단위 연속 확정은 최초 시각과 수량을 한 번만 기록한다', () {
    final first = repository.admit(scope, 'demo-unit-1');
    now = now.add(const Duration(minutes: 1));
    final replay = repository.admit(scope, 'demo-unit-1');

    expect(first.verdict, EntryVerdict.admitted);
    expect(first.guest!.remaining, 1);
    expect(first.enteredAt, DateTime.utc(2026, 11, 28, 9, 30));
    expect(replay.verdict, EntryVerdict.duplicate);
    expect(replay.enteredAt, DateTime.utc(2026, 11, 28, 9, 30));
    expect(replay.guest!.remaining, 1);
    expect(repository.totals(scope)!.entered, 1);
  });

  test('독립 원장 A의 범위로 B에 입장할 수 없고 B의 이력과 잔여는 유지된다', () {
    final other = SyntheticEntryRepository(clock: () => now);
    addTearDown(other.dispose);

    final result = other.admit(scope, 'demo-unit-1');

    expect(result.verdict, EntryVerdict.denied);
    expect(result.guest, isNull);
    expect(result.enteredAt, isNull);
    expect(other.totals(other.scope)!.entered, 0);
    expect(other.totals(other.scope)!.confirmed, 3);
    final untouched = other.inspect(other.scope, 'demo-unit-1');
    expect(untouched.verdict, EntryVerdict.ready);
    expect(untouched.guest!.remaining, 2);
    expect(untouched.enteredAt, isNull);
  });

  test('같은 신청의 다른 단위는 별도로 입장하고 소진 후 양쪽 모두 중복이다', () {
    repository.admit(scope, 'demo-unit-1');
    now = now.add(const Duration(minutes: 2));

    final second = repository.admit(scope, 'demo-unit-2');

    expect(second.verdict, EntryVerdict.admitted);
    expect(second.guest!.remaining, 0);
    expect(second.enteredAt, DateTime.utc(2026, 11, 28, 9, 32));
    expect(repository.totals(scope)!.entered, 2);
    expect(
      repository.inspect(scope, 'demo-unit-1').verdict,
      EntryVerdict.duplicate,
    );
    expect(
      repository.inspect(scope, 'demo-unit-2').verdict,
      EntryVerdict.duplicate,
    );
  });

  for (final sample in const [
    (id: 'demo-other', verdict: EntryVerdict.wrongConcert),
    (id: 'demo-unknown', verdict: EntryVerdict.unknown),
    (id: 'demo-expired', verdict: EntryVerdict.expired),
    (id: 'demo-cancelled', verdict: EntryVerdict.cancelled),
    (id: 'demo-pending', verdict: EntryVerdict.unpaid),
  ]) {
    test('${sample.verdict.name} 확정은 정보를 노출하거나 원장을 변경하지 않는다', () {
      final result = repository.admit(scope, sample.id);

      expect(result.verdict, sample.verdict);
      expect(result.guest, isNull);
      expect(result.enteredAt, isNull);
      expect(repository.totals(scope)!.entered, 0);
    });
  }

  test('결과 조회 이후 권한을 잃으면 ready 결과로 확정할 수 없다', () {
    expect(
      repository.inspect(scope, 'demo-unit-1').verdict,
      EntryVerdict.ready,
    );
    repository.revokeOperator(scope);

    final result = repository.admit(scope, 'demo-unit-1');

    expect(result.verdict, EntryVerdict.denied);
    expect(result.guest, isNull);
    expect(result.enteredAt, isNull);
    expect(repository.totals(scope), isNull);
  });

  test('결과 조회 이후 신청 취소를 확정 시 다시 읽는다', () {
    expect(
      repository.inspect(scope, 'demo-unit-1').verdict,
      EntryVerdict.ready,
    );
    repository.cancelBooking('demo-booking-pair');

    final result = repository.admit(scope, 'demo-unit-1');

    expect(result.verdict, EntryVerdict.cancelled);
    expect(result.enteredAt, isNull);
    expect(repository.totals(scope)!.entered, 0);
    expect(repository.totals(scope)!.confirmed, 1);
  });

  test('만료 경계에 도달한 확정은 거절하고 소비하지 않는다', () {
    expect(
      repository.inspect(scope, 'demo-unit-1').verdict,
      EntryVerdict.ready,
    );
    now = DateTime.utc(2026, 11, 29);
    final result = repository.admit(scope, 'demo-unit-1');
    now = DateTime.utc(2026, 11, 28, 9, 30);

    expect(result.verdict, EntryVerdict.expired);
    expect(
      repository.inspect(scope, 'demo-unit-1').verdict,
      EntryVerdict.ready,
    );
    expect(repository.totals(scope)!.entered, 0);
  });

  for (final target in const [
    (concert: 'demo-concert', actor: 'demo-other-operator'),
    (concert: 'demo-other-concert', actor: 'demo-operator'),
  ]) {
    test('${target.concert}/${target.actor} 전환 후 과거 범위는 재사용할 수 없다', () {
      repository.inspect(scope, 'demo-unit-1');
      final switched = repository.activate(target.concert, target.actor);
      final stale = repository.admit(scope, 'demo-unit-1');
      final unauthorized = repository.admit(switched, 'demo-unit-1');
      final fresh = repository.activate('demo-concert', 'demo-operator');

      expect(stale.verdict, EntryVerdict.denied);
      expect(unauthorized.verdict, EntryVerdict.denied);
      expect(
        repository.admit(scope, 'demo-unit-1').verdict,
        EntryVerdict.denied,
      );
      expect(repository.totals(fresh)!.entered, 0);
      expect(
        repository.admit(fresh, 'demo-unit-1').verdict,
        EntryVerdict.admitted,
      );
    });
  }

  test('범위 종료 후 보관한 저장소 참조로 입장할 수 없다', () {
    repository.dispose();

    expect(repository.admit(scope, 'demo-unit-1').verdict, EntryVerdict.denied);
    expect(repository.totals(scope), isNull);
  });
}
