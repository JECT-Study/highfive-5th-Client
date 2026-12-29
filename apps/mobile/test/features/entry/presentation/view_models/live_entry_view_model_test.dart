import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/entry/data/repositories/live_entry_repository.dart';
import 'package:highfive/features/entry/models/live_entry.dart';
import 'package:highfive/features/entry/presentation/providers/live_entry_providers.dart';
import 'package:highfive/features/entry/presentation/view_models/live_entry_view_model.dart';

const _totals = LiveEntryStatus(
  confirmedCount: 3,
  enteredCount: 1,
  salesLimit: 5,
  overLimit: false,
);
LiveEntryGuest _guest(int id, {int? remaining = 2}) => LiveEntryGuest(
  bookingId: id,
  name: '관객',
  phoneLast4: '0051',
  quantity: 3,
  remainingCount: remaining,
  status: 'ENTERED',
);
LiveEntryReceipt _receipt(int id) =>
    LiveEntryReceipt(guest: _guest(id), enteredAt: '2026-12-07T18:23:00');

class _Repository implements LiveEntryRepository {
  Future<LiveEntryStatus> Function() readStatus = () async => _totals;
  Future<List<LiveEntryGuest>> Function(String query) find = (_) async => [
    _guest(9),
  ];
  Future<LiveEntryReceipt> Function() admit = () async => _receipt(9);
  var statusReads = 0;
  final queries = <String>[];
  final bookingIds = <int>[];
  final tokens = <String>[];

  @override
  Future<LiveEntryStatus> status(int concertId) {
    statusReads++;
    return readStatus();
  }

  @override
  Future<List<LiveEntryGuest>> search(int concertId, String name) {
    queries.add(name);
    return find(name);
  }

  @override
  Future<LiveEntryReceipt> enterBooking(int concertId, int bookingId) {
    bookingIds.add(bookingId);
    return admit();
  }

  @override
  Future<LiveEntryReceipt> scan(int concertId, String token) {
    tokens.add(token);
    return admit();
  }
}

void main() {
  late ProviderContainer container;
  late _Repository repo;
  late LiveEntryViewModel vm;
  final provider = liveEntryProvider(17);
  LiveEntryState read() => container.read(provider);
  setUp(() async {
    repo = _Repository();
    container = ProviderContainer(
      overrides: [liveEntryRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    final ready = Completer<void>();
    container.listen(provider, (_, value) {
      if (value.status.hasValue && !ready.isCompleted) ready.complete();
    });
    vm = container.read(provider.notifier);
    await ready.future;
  });
  test('입금자명 검색의 늦은 응답으로 다른 사람의 신청을 입장시키지 않는다', () async {
    final first = Completer<List<LiveEntryGuest>>();
    repo.find = (query) =>
        query == '이전' ? first.future : Future.value([_guest(13)]);
    final stale = vm.search('이전');
    await vm.search('현재');
    first.complete([_guest(9)]);
    await stale;
    await vm.enterBooking(9);
    expect(repo.bookingIds, isEmpty);
    expect(read().results.requireValue.single.bookingId, 13);
    await vm.search('  ');
    expect(read().results.requireValue, isEmpty);
    expect(repo.queries, ['이전', '현재']);
  });
  test('대기 중인 입장은 한 번만 보내고 성공 뒤 최신 잔여 매수를 사용한다', () async {
    final pending = Completer<LiveEntryReceipt>();
    repo.admit = () => pending.future;
    await vm.search('관객');
    final first = vm.enterBooking(9);
    await vm.enterBooking(9);
    await vm.scan('qr');
    expect(repo.bookingIds, [9]);
    expect(repo.tokens, isEmpty);
    repo.find = (_) async => [_guest(9, remaining: 0)];
    pending.complete(_receipt(9));
    await first;
    expect(read().admission.requireValue!.guest.bookingId, 9);
    expect(repo.queries, ['관객', '관객']);
    await vm.enterBooking(9);
    expect(repo.bookingIds, [9]);
  });
  test('잔여 인원이 있어도 전액을 확인하지 않은 현장 신청은 입장시키지 않는다', () async {
    repo.find = (_) async => const [
      LiveEntryGuest(
        bookingId: 9,
        name: '관객',
        phoneLast4: '0051',
        quantity: 2,
        remainingCount: 2,
        status: 'ONSITE',
      ),
    ];
    await vm.search('관객');
    expect(read().results.requireValue.single.canEnter, isTrue);
    await vm.enterBooking(9);
    expect(repo.bookingIds, isEmpty);
    expect(read().admission.requireValue, isNull);
  });
  test('카메라에서 같은 QR을 다시 감지해도 한 번만 처리한다', () async {
    await vm.scan('첫 QR');
    await vm.scan('첫 QR');
    expect(repo.tokens, ['첫 QR']);
    await vm.scan('다음 QR');
    expect(repo.tokens, ['첫 QR', '다음 QR']);
  });
  test('시간 초과 뒤 최신 현황과 명단을 확인할 때까지 수동 재처리도 막는다', () async {
    await vm.search('관객');
    repo.admit = () async => throw const NetworkException();
    await vm.enterBooking(9);
    expect(read().needsReconciliation, isTrue);
    await vm.enterBooking(9);
    await vm.scan('qr');
    await vm.search('다른 사람');
    expect(repo.bookingIds, [9]);
    expect(repo.tokens, isEmpty);
    repo.find = (_) async => throw const NetworkException();
    await vm.reconcile();
    expect(read().needsReconciliation, isTrue);
    repo.find = (_) async => [_guest(9, remaining: 0)];
    await vm.reconcile();
    expect(read().needsReconciliation, isFalse);
    expect(read().results.requireValue.single.canEnter, isFalse);
    expect(repo.queries.last, '관객');
    await vm.enterBooking(9);
    expect(repo.bookingIds, [9]);
  });
  test('검색 중 접근 권한이 사라지면 이전 검색이나 입장 결과를 되살리지 않는다', () async {
    final pending = Completer<List<LiveEntryGuest>>();
    repo.find = (_) => pending.future;
    final stale = vm.search('관객');
    repo.readStatus = () async =>
        throw const ApiException(statusCode: 403, code: 'AUTH_005');
    await vm.refreshStatus();
    pending.complete([_guest(9)]);
    await stale;
    expect(read().status.hasError, isTrue);
    expect(read().results.requireValue, isEmpty);
    expect(read().query, isEmpty);
    await vm.scan('qr');
    expect(repo.tokens, isEmpty);
  });
  test('명단 권한 거절 후 현황 권한을 재확인해야 QR 입장을 재개한다', () async {
    await vm.search('관객');
    final checking = Completer<void>();
    final permission = Completer<LiveEntryStatus>();
    repo.readStatus = () {
      if (!checking.isCompleted) checking.complete();
      return permission.future;
    };
    repo.find = (_) async =>
        throw const ApiException(statusCode: 403, code: 'AUTH_005');

    final denied = vm.search('다른 관객');
    await checking.future;
    expect(read().canSearchByName, isFalse);
    expect(read().query, isEmpty);
    expect(read().results.requireValue, isEmpty);
    await vm.scan('확인 중 QR');
    expect(repo.tokens, isEmpty);

    permission.complete(_totals);
    await denied;
    expect(read().status.requireValue, _totals);
    expect(read().canSearchByName, isFalse);
    await vm.search('재검색');
    await vm.enterBooking(9);
    await vm.scan('확인 후 QR');
    expect(repo.queries, ['관객', '다른 관객']);
    expect(repo.bookingIds, isEmpty);
    expect(repo.tokens, ['확인 후 QR']);
    expect(read().admission.requireValue?.guest.bookingId, 9);
  });

  test('명단과 현황 모두 권한을 거절하면 이전 관객 정보와 QR 입장을 막는다', () async {
    await vm.search('관객');
    await vm.scan('앞선 QR');
    expect(read().admission.requireValue, isNotNull);
    repo.find = (_) async =>
        throw const ApiException(statusCode: 403, code: 'AUTH_005');
    repo.readStatus = () async =>
        throw const ApiException(statusCode: 403, code: 'AUTH_005');

    await vm.search('다른 관객');
    expect(read().status.hasError, isTrue);
    expect(read().query, isEmpty);
    expect(read().results.requireValue, isEmpty);
    expect(read().admission.asData?.value, isNull);
    await vm.scan('권한 없는 QR');
    expect(repo.tokens, ['앞선 QR']);
  });

  for (final exhaustedByReceipt in [false, true]) {
    final source = exhaustedByReceipt ? '잔여 0매 영수증' : 'ENTRY_005';
    test('$source 확인 후에는 잔여 수가 없는 명단을 다시 받아도 재입장시키지 않는다', () async {
      repo.find = (_) async => [_guest(9, remaining: null), _guest(13)];
      await vm.search('관객');
      expect(read().results.requireValue.first.canEnter, isTrue);
      repo.admit = () async {
        if (!exhaustedByReceipt) {
          throw const ApiException(statusCode: 409, code: 'ENTRY_005');
        }
        return LiveEntryReceipt(
          guest: _guest(9, remaining: 0),
          enteredAt: '2026-12-07T18:23:00',
        );
      };
      await vm.enterBooking(9);
      expect(read().admission.hasError, !exhaustedByReceipt);
      if (!exhaustedByReceipt) {
        expect((read().admission.error as ApiException).code, 'ENTRY_005');
      }
      await vm.search('');
      await vm.search('관객');
      final rows = read().results.requireValue;
      expect(rows.first.canEnter, isFalse);
      expect(rows.last.canEnter, isTrue);
      await vm.enterBooking(9);
      expect(repo.bookingIds, [9]);
    });
  }

  test('계정 교체 전에 시작한 입장 응답은 다음 계정에 남지 않는다', () async {
    final pending = Completer<LiveEntryReceipt>();
    repo.admit = () => pending.future;
    final stale = vm.scan('다른 계정의 QR');
    final next = _Repository();
    container.updateOverrides([
      liveEntryRepositoryProvider.overrideWithValue(next),
    ]);
    await container.pump();
    pending.complete(_receipt(9));
    await stale;
    expect(read().admission.asData?.value, isNull);
    expect(next.statusReads, 1);
  });
  test('입장 성공 직후 현황 조회가 실패해도 예전 잔여 인원으로 재입장시키지 않는다', () async {
    await vm.search('관객');
    repo.readStatus = () async => throw const NetworkException();
    await vm.enterBooking(9);
    expect(read().admission.requireValue?.guest.bookingId, 9);
    expect(read().results.requireValue, isEmpty);
    repo.readStatus = () async => _totals;
    await vm.refreshStatus();
    await vm.enterBooking(9);
    expect(repo.bookingIds, [9]);
  });

  test('동시에 새로고침해도 한 번만 조회한다', () async {
    final pending = Completer<LiveEntryStatus>();
    repo.readStatus = () => pending.future;
    final refresh = vm.refreshStatus();
    await vm.refreshStatus();
    expect(repo.statusReads, 2);
    pending.complete(_totals);
    await refresh;
  });
}
