import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_favorite_repository.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_list_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_summary.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/view_models/recruit_favorite_list_view_model.dart';

import '../../fake_recruit_favorite_repository.dart';

/// 요청을 기록한다. [list]·[write]가 서버 응답을 흉내 낸다.
class _Favorites implements RecruitFavoriteRepository {
  _Favorites({Future<void> Function()? write}) : write = write ?? (() async {});

  /// [page]번째 페이지 응답. 기본은 예시 공고 3개 한 페이지.
  Future<RecruitPostPage> Function(int page) list = (_) async => _onePage(
    FakeRecruitFavoriteRepository.samples(today: DateTime(2026, 12, 1)),
  );
  final Future<void> Function() write;
  final calls = <String>[];

  @override
  Future<RecruitPostPage> fetchFavorites({required int page}) {
    calls.add('fetch $page');
    return list(page);
  }

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) {
    calls.add('favorite $recruitPostId $favorite');
    return write();
  }
}

RecruitPostPage _onePage(
  List<RecruitPostSummary> items, {
  bool hasNext = false,
}) => (items: items, hasNext: hasNext, totalCount: items.length);

/// 찜한 공고 [id]번들. 서버 공고처럼 양수 ID.
List<RecruitPostSummary> _posts(Iterable<int> ids) => [
  for (final id in ids)
    RecruitPostSummary(
      recruitPostId: id,
      title: '공고 $id',
      posterImageUrl: null,
      genres: const [],
      region: '서울 마포구',
      closed: false,
      deadline: null,
      careerLevel: null,
      joinedTeamCount: 0,
      recruitTeamCount: 1,
      favorite: true,
    ),
];

/// 한 페이지 가득 (1..20번).
final _fullPage = _posts(
  List.generate(RecruitFavoriteRepository.pageSize, (index) => index + 1),
);

Future<ProviderContainer> _open(_Favorites favorites) async {
  final container = ProviderContainer(
    overrides: [recruitFavoriteRepositoryProvider.overrideWithValue(favorites)],
  );
  addTearDown(container.dispose);
  container.listen(recruitFavoriteListProvider, (_, _) {});
  await pumpEventQueue();
  return container;
}

RecruitFavoriteListState _state(ProviderContainer container) =>
    container.read(recruitFavoriteListProvider);

RecruitFavoriteListViewModel _viewModel(ProviderContainer container) =>
    container.read(recruitFavoriteListProvider.notifier);

List<(int, bool)> _cards(ProviderContainer container) => [
  for (final item in _state(container).items)
    (item.recruitPostId, item.favorite),
];

void main() {
  test('열면 찜한 공고를 읽는다', () async {
    final favorites = _Favorites();
    final container = await _open(favorites);

    expect(_state(container).status, RecruitFavoriteListStatus.ready);
    expect(_cards(container), [
      (-990201, true),
      (-990202, true),
      (-990203, true),
    ]);
  });

  test('읽지 못하면 실패를 알리고, 다시 시도하면 다시 읽는다', () async {
    final favorites = _Favorites()
      ..list = (_) async =>
          throw const RecruitPostFailure(RecruitPostFailureReason.failed);
    final container = await _open(favorites);
    expect(_state(container).status, RecruitFavoriteListStatus.failed);

    favorites.list = (_) async => _onePage(const []);
    await _viewModel(container).reload();

    expect(_state(container).status, RecruitFavoriteListStatus.ready);
    expect(_state(container).items, isEmpty);
  });

  test('찜을 풀면 카드는 선 아이콘으로 남고 바로 되돌리기 안내를 알린다', () async {
    final response = Completer<void>();
    final favorites = _Favorites(write: () => response.future);
    final container = await _open(favorites);

    final sending = _viewModel(container).toggleFavorite(-990202);

    expect(_cards(container)[1], (-990202, false));
    expect(_state(container).released, -990202);
    response.complete();
    await sending;
    expect(favorites.calls.last, 'favorite -990202 false');
  });

  test('되돌리기 하면 다시 찜하고, 안내가 닫혀도 목록에 남는다', () async {
    final favorites = _Favorites();
    final container = await _open(favorites);
    final viewModel = _viewModel(container);

    await viewModel.toggleFavorite(-990202);
    viewModel.releaseShown();
    await viewModel.undo(-990202);
    viewModel.removeReleased(-990202);

    expect(favorites.calls, [
      'fetch 1',
      'favorite -990202 false',
      'favorite -990202 true',
    ]);
    expect(_cards(container)[1], (-990202, true));
  });

  test('되돌리지 않고 안내가 닫히면 목록에서 빠진다', () async {
    final favorites = _Favorites();
    final container = await _open(favorites);
    final viewModel = _viewModel(container);

    await viewModel.toggleFavorite(-990202);
    viewModel.removeReleased(-990202);

    expect(_cards(container), [(-990201, true), (-990203, true)]);
  });

  test('보내는 중에는 같은 공고를 다시 보내지 않는다', () async {
    final response = Completer<void>();
    final favorites = _Favorites(write: () => response.future);
    final container = await _open(favorites);
    final viewModel = _viewModel(container);

    final first = viewModel.toggleFavorite(-990201);
    await viewModel.toggleFavorite(-990201);
    await viewModel.undo(-990201);
    response.complete();
    await first;

    expect(favorites.calls, ['fetch 1', 'favorite -990201 false']);
  });

  test('찜 해제가 실패하면 되돌리고 실패를 한 번 알린다', () async {
    final favorites = _Favorites(write: () async => throw Exception('연결 끊김'));
    final container = await _open(favorites);
    final viewModel = _viewModel(container);

    await viewModel.toggleFavorite(-990202);

    expect(_cards(container)[1], (-990202, true));
    expect(_state(container).failure, RecruitPostFailureReason.failed);
    viewModel.dismissFailure();
    expect(_state(container).failure, isNull);
  });

  test('지워진 공고라 실패하면 목록에서 뺀다', () async {
    final favorites = _Favorites(
      write: () async =>
          throw const RecruitPostFailure(RecruitPostFailureReason.postMissing),
    );
    final container = await _open(favorites);

    await _viewModel(container).toggleFavorite(-990203);

    expect(_cards(container), [(-990201, true), (-990202, true)]);
    expect(_state(container).failure, RecruitPostFailureReason.postMissing);
  });

  group('다음 페이지', () {
    test('끝에 닿으면 다음 페이지를 붙이고, 이미 있는 공고는 뺀다', () async {
      final favorites = _Favorites()
        ..list = (page) async => page == 1
            ? _onePage(_fullPage, hasNext: true)
            : _onePage(_posts([20, 21, 22]));
      final container = await _open(favorites);
      expect(_state(container).hasNext, isTrue);

      await _viewModel(container).loadMore();

      expect(favorites.calls, ['fetch 1', 'fetch 2']);
      expect(_state(container).items.map((item) => item.recruitPostId), [
        ...List.generate(20, (index) => index + 1),
        21,
        22,
      ]);
      expect(_state(container).hasNext, isFalse);

      // 더 없으면 묻지 않는다.
      await _viewModel(container).loadMore();
      expect(favorites.calls, ['fetch 1', 'fetch 2']);
    });

    test('찜을 풀어 빠진 만큼 서버 목록이 당겨져도 공고를 건너뛰지 않는다', () async {
      final favorites = _Favorites()
        ..list = (page) async => _onePage(_fullPage, hasNext: true);
      final container = await _open(favorites);
      final viewModel = _viewModel(container);

      await viewModel.toggleFavorite(3);
      viewModel.removeReleased(3);
      await viewModel.loadMore();

      // 서버에 남은 찜은 19개 → 21번째 공고는 아직 1페이지에 있다.
      expect(favorites.calls.last, 'fetch 1');
    });

    test('읽는 중에는 다시 묻지 않는다', () async {
      final next = Completer<RecruitPostPage>();
      final favorites = _Favorites()
        ..list = (page) async =>
            page == 1 ? _onePage(_fullPage, hasNext: true) : next.future;
      final container = await _open(favorites);
      final viewModel = _viewModel(container);

      final first = viewModel.loadMore();
      expect(_state(container).loadingMore, isTrue);
      await viewModel.loadMore();
      next.complete(_onePage(const []));
      await first;

      expect(favorites.calls, ['fetch 1', 'fetch 2']);
      expect(_state(container).loadingMore, isFalse);
    });

    test('실패하면 더 불러오기를 알리고, 스크롤로는 다시 묻지 않고 더 불러오기로 다시 읽는다', () async {
      var failNext = true;
      final favorites = _Favorites()
        ..list = (page) async {
          if (page == 1) return _onePage(_fullPage, hasNext: true);
          if (failNext) throw Exception('연결 끊김');
          return _onePage(_posts([21]));
        };
      final container = await _open(favorites);
      final viewModel = _viewModel(container);

      await viewModel.loadMore();
      expect(_state(container).loadMoreFailed, isTrue);
      expect(_state(container).items, hasLength(20));

      failNext = false;
      await viewModel.loadMore();
      expect(favorites.calls, ['fetch 1', 'fetch 2']);

      await viewModel.retryLoadMore();
      expect(favorites.calls, ['fetch 1', 'fetch 2', 'fetch 2']);
      expect(_state(container).loadMoreFailed, isFalse);
      expect(_state(container).items.last.recruitPostId, 21);
    });

    test('다시 읽으면 늦게 온 다음 페이지 응답은 버린다', () async {
      final late = Completer<RecruitPostPage>();
      final favorites = _Favorites()
        ..list = (page) async =>
            page == 1 ? _onePage(_fullPage, hasNext: true) : late.future;
      final container = await _open(favorites);
      final viewModel = _viewModel(container);

      final loading = viewModel.loadMore();
      await viewModel.reload();
      late.complete(_onePage(_posts([99])));
      await loading;

      expect(_state(container).items, hasLength(20));
      expect(
        _state(container).items.map((item) => item.recruitPostId),
        isNot(contains(99)),
      );
      expect(_state(container).loadingMore, isFalse);
    });

    test('보이는 카드를 모두 뺐는데 서버에 더 있으면 처음부터 다시 읽는다', () async {
      final favorites = _Favorites()
        ..list = (_) async => _onePage(_posts([1]), hasNext: true);
      final container = await _open(favorites);

      _viewModel(container).applyDeleted(1);
      await pumpEventQueue();

      expect(favorites.calls, ['fetch 1', 'fetch 1']);
      expect(_cards(container), [(1, true)]);
    });
  });
}
