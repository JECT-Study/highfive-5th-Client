import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/data/repositories/my_concerts_repository.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/models/my_concert.dart';
import 'package:highfive/features/performances/presentation/providers/my_concerts_providers.dart';
import 'package:highfive/features/performances/presentation/view_models/my_concerts_view_model.dart';

class _Repository implements MyConcertsRepository {
  _Repository(this.respond);

  final Future<MyConcertPage> Function(MyConcertType, int) respond;
  final calls = <(MyConcertType, int)>[];

  @override
  Future<MyConcertPage> fetchPage(MyConcertType type, {required int page}) {
    calls.add((type, page));
    return respond(type, page);
  }
}

MyConcert _concert(int id, [String? performDate]) => MyConcert(
  concertId: id,
  title: '공연 $id',
  status: ConcertStatus.preparing,
  performDate: performDate,
  startTime: null,
  area: null,
  isHost: false,
  posterImageUrl: null,
);

final _ongoing = myConcertsViewModelProvider(MyConcertType.ongoing);
final _past = myConcertsViewModelProvider(MyConcertType.past);

ProviderContainer _container(_Repository repository) {
  final container = ProviderContainer(
    overrides: [myConcertsRepositoryProvider.overrideWithValue(repository)],
  );
  addTearDown(container.dispose);
  container.listen(_ongoing, (_, _) {});
  container.listen(_past, (_, _) {});
  return container;
}

void main() {
  test('두 첫 페이지를 동시에 읽고 날짜를 다시 비교하거나 서버 순서를 바꾸지 않는다', () async {
    final ongoing = Completer<MyConcertPage>();
    final past = Completer<MyConcertPage>();
    final repository = _Repository(
      (type, _) => type == MyConcertType.ongoing ? ongoing.future : past.future,
    );
    final container = _container(repository);
    expect(repository.calls, [
      (MyConcertType.ongoing, 1),
      (MyConcertType.past, 1),
    ]);

    final history = [_concert(4, '2099-01-01')];
    past.complete((items: history, hasNext: false));
    expect((await container.read(_past.future)).items, history);
    expect(container.read(_ongoing).isLoading, isTrue);

    final current = [
      _concert(3, '2000-01-02'),
      _concert(1, '2000-01-01'),
      _concert(2),
    ];
    ongoing.complete((items: current, hasNext: true));
    expect((await container.read(_ongoing.future)).items, current);
  });

  test('hasNext가 있는 목록만 더 읽고 연속 탭과 겹친 공연 ID를 한 번만 반영한다', () async {
    final page2 = Completer<MyConcertPage>();
    final repository = _Repository((type, page) async {
      if (type == MyConcertType.past) {
        return (items: <MyConcert>[], hasNext: false);
      }
      if (page == 2) return page2.future;
      return (items: [_concert(1)], hasNext: true);
    });
    final container = _container(repository);
    await container.read(_ongoing.future);
    await container.read(_past.future);

    final active = container.read(_ongoing.notifier);
    final more = active.loadMore();
    await active.loadMore();
    await container.read(_past.notifier).loadMore();
    expect(container.read(_ongoing).requireValue.more.isLoading, isTrue);
    page2.complete((items: [_concert(1), _concert(2)], hasNext: false));
    await more;
    await active.loadMore();

    expect(repository.calls, [
      (MyConcertType.ongoing, 1),
      (MyConcertType.past, 1),
      (MyConcertType.ongoing, 2),
    ]);
    final state = container.read(_ongoing).requireValue;
    expect(state.items.map((value) => value.concertId), [1, 2]);
    expect(state.page, 2);
    expect(state.hasNext, isFalse);
  });

  test('다음 페이지 실패 시 기존 항목을 유지하고 같은 페이지에서 재시도한다', () async {
    var failMore = true;
    final repository = _Repository((type, page) async {
      if (page == 2 && failMore) throw Exception('network');
      return (items: [_concert(page)], hasNext: page == 1);
    });
    final container = _container(repository);
    await container.read(_ongoing.future);
    await container.read(_past.future);

    final history = container.read(_past.notifier);
    await history.loadMore();
    final failed = container.read(_past).requireValue;
    expect(failed.page, 1);
    expect(failed.items.single.concertId, 1);
    expect(failed.more.hasError, isTrue);

    failMore = false;
    await history.loadMore();
    expect(
      repository.calls
          .where((call) => call.$1 == MyConcertType.past)
          .map((call) => call.$2),
      [1, 2, 2],
    );
    expect(container.read(_past).requireValue.items.map((c) => c.concertId), [
      1,
      2,
    ]);
    expect(container.read(_ongoing).requireValue.page, 1);
  });

  test('첫 페이지를 새로 읽은 후 뒤늦게 받은 이전 세대의 다음 페이지를 버린다', () async {
    final oldPage2 = Completer<MyConcertPage>();
    var first = _concert(1);
    final repository = _Repository((type, page) async {
      if (page == 2) return oldPage2.future;
      return (items: [first], hasNext: true);
    });
    final container = _container(repository);
    await container.read(_ongoing.future);
    await container.read(_past.future);

    final pending = container.read(_ongoing.notifier).loadMore();
    first = _concert(7);
    await container.refresh(_ongoing.future);
    oldPage2.complete((items: [_concert(9)], hasNext: false));
    await pending;

    final state = container.read(_ongoing).requireValue;
    expect(state.items.single.concertId, 7);
    expect(state.page, 1);
    expect(state.hasNext, isTrue);
  });
}
