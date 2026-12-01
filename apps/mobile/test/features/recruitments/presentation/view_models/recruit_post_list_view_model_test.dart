import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_list_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_filter.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';
import 'package:highfive/features/recruitments/models/recruit_post_summary.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/view_models/recruit_post_list_view_model.dart';

/// 요청마다 [Completer]를 남겨 테스트가 응답 순서를 정한다.
class _Posts implements RecruitPostListRepository {
  final pages =
      <
        ({RecruitPostFilter filter, int page, Completer<RecruitPostPage> reply})
      >[];
  final favorites = <({int id, bool favorite, Completer<void> reply})>[];

  @override
  Future<RecruitPostPage> fetchPage(
    RecruitPostFilter filter, {
    required int page,
  }) {
    final reply = Completer<RecruitPostPage>();
    pages.add((filter: filter, page: page, reply: reply));
    return reply.future;
  }

  @override
  Future<RecruitBandPage> fetchBandPage(
    RecruitPostFilter filter, {
    required int page,
  }) => throw UnimplementedError();

  @override
  Future<List<RecruitRegion>> fetchRegions() async => const [];

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) {
    final reply = Completer<void>();
    favorites.add((id: recruitPostId, favorite: favorite, reply: reply));
    return reply.future;
  }
}

RecruitPostSummary _post(int id, {bool favorite = false}) => RecruitPostSummary(
  recruitPostId: id,
  title: '공연 $id',
  posterImageUrl: null,
  genres: const [RecruitGenre.rock],
  region: '서울 마포구',
  closed: false,
  deadline: null,
  careerLevel: RecruitCareerLevel.any,
  joinedTeamCount: 0,
  recruitTeamCount: 2,
  favorite: favorite,
);

RecruitPostPage _page(List<int> ids, {bool hasNext = false, int? total}) => (
  items: [for (final id in ids) _post(id)],
  hasNext: hasNext,
  totalCount: total ?? ids.length,
);

({ProviderContainer container, _Posts posts}) _open(RecruitPostListMode mode) {
  final posts = _Posts();
  final container = ProviderContainer(
    overrides: [recruitPostListRepositoryProvider.overrideWithValue(posts)],
  );
  addTearDown(container.dispose);
  container.listen(recruitPostListProvider(mode), (_, _) {});
  return (container: container, posts: posts);
}

extension on ProviderContainer {
  RecruitPostListState get list =>
      read(recruitPostListProvider(RecruitPostListMode.browse));
  RecruitPostListViewModel get viewModel =>
      read(recruitPostListProvider(RecruitPostListMode.browse).notifier);
}

/// 대기 중인 microtask·then을 돌린다.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('팀 모집 탭은 열자마자 첫 페이지를 읽는다', () async {
    final (:container, :posts) = _open(RecruitPostListMode.browse);
    await _settle();

    expect(container.list.status, RecruitPostListStatus.loading);
    expect(posts.pages.single.page, 1);

    posts.pages.single.reply.complete(_page([1, 2], total: 12));
    await _settle();

    expect(container.list.status, RecruitPostListStatus.ready);
    expect(container.list.items.map((post) => post.recruitPostId), [1, 2]);
    expect(container.list.totalCount, 12);
  });

  test('검색 화면은 검색어를 넣기 전에는 읽지 않는다', () async {
    final (:container, :posts) = _open(RecruitPostListMode.search);
    await _settle();

    final provider = recruitPostListProvider(RecruitPostListMode.search);
    expect(container.read(provider).status, RecruitPostListStatus.idle);
    expect(posts.pages, isEmpty);

    container.read(provider.notifier).search('  소음 ');
    expect(posts.pages.single.filter.keyword, '소음');

    container.read(provider.notifier).search(' ');
    expect(container.read(provider).status, RecruitPostListStatus.idle);
  });

  test('첫 페이지 실패는 failed, 다시 시도하면 다시 읽는다', () async {
    final (:container, :posts) = _open(RecruitPostListMode.browse);
    await _settle();
    posts.pages.single.reply.completeError(
      const RecruitPostFailure(RecruitPostFailureReason.failed),
    );
    await _settle();
    expect(container.list.status, RecruitPostListStatus.failed);

    unawaited(container.viewModel.refresh());

    expect(container.list.status, RecruitPostListStatus.loading);
    expect(posts.pages, hasLength(2));
  });

  test('조건을 바꾸면 이전 조건의 늦은 응답은 버린다', () async {
    final (:container, :posts) = _open(RecruitPostListMode.browse);
    await _settle();
    const rock = RecruitPostFilter(genres: {RecruitGenre.rock});

    container.viewModel.applyFilter(rock);
    posts.pages[1].reply.complete(_page([5]));
    await _settle();
    posts.pages[0].reply.complete(_page([1, 2]));
    await _settle();

    expect(container.list.filter, rock);
    expect(container.list.items.map((post) => post.recruitPostId), [5]);
  });

  test('같은 조건은 다시 읽지 않고, 필터 초기화는 검색어를 남긴다', () async {
    final (:container, :posts) = _open(RecruitPostListMode.browse);
    await _settle();
    posts.pages.single.reply.complete(_page([1]));
    await _settle();

    container.viewModel.applyFilter(const RecruitPostFilter());
    expect(posts.pages, hasLength(1));

    container.viewModel
      ..applyFilter(const RecruitPostFilter(keyword: '소음', hideClosed: true))
      ..clearFilters();

    expect(posts.pages.last.filter, const RecruitPostFilter(keyword: '소음'));
  });

  test('다음 페이지는 한 번만 부르고 이어 붙이며 겹친 공고는 뺀다', () async {
    final (:container, :posts) = _open(RecruitPostListMode.browse);
    await _settle();
    posts.pages.single.reply.complete(_page([1, 2], hasNext: true));
    await _settle();

    unawaited(container.viewModel.loadMore());
    unawaited(container.viewModel.loadMore());
    expect(posts.pages, hasLength(2));
    expect(posts.pages.last.page, 2);
    expect(container.list.loadingMore, isTrue);

    posts.pages.last.reply.complete(_page([2, 3]));
    await _settle();

    expect(container.list.items.map((post) => post.recruitPostId), [1, 2, 3]);
    expect(container.list.hasNext, isFalse);

    await container.viewModel.loadMore();
    expect(posts.pages, hasLength(2));
  });

  test('다음 페이지 실패는 목록을 남기고 loadMoreFailed', () async {
    final (:container, :posts) = _open(RecruitPostListMode.browse);
    await _settle();
    posts.pages.single.reply.complete(_page([1], hasNext: true));
    await _settle();

    unawaited(container.viewModel.loadMore());
    posts.pages.last.reply.completeError(StateError('network'));
    await _settle();

    expect(container.list.items, hasLength(1));
    expect(container.list.loadMoreFailed, isTrue);
    expect(container.list.loadingMore, isFalse);
  });

  group('찜', () {
    Future<({ProviderContainer container, _Posts posts})> ready() async {
      final opened = _open(RecruitPostListMode.browse);
      await _settle();
      opened.posts.pages.single.reply.complete(_page([1, 2]));
      await _settle();
      return opened;
    }

    test('먼저 바꿔 보이고, 응답 전에는 다시 눌러도 보내지 않는다', () async {
      final (:container, :posts) = await ready();

      unawaited(container.viewModel.toggleFavorite(1));
      unawaited(container.viewModel.toggleFavorite(1));

      expect(container.list.items.first.favorite, isTrue);
      expect(container.list.favoritePending, {1});
      expect(posts.favorites.single.favorite, isTrue);

      posts.favorites.single.reply.complete();
      await _settle();

      expect(container.list.favoritePending, isEmpty);
      expect(container.list.items.first.favorite, isTrue);
    });

    test('실패하면 되돌리고 안내한다', () async {
      final (:container, :posts) = await ready();

      unawaited(container.viewModel.toggleFavorite(1));
      posts.favorites.single.reply.completeError(
        const RecruitPostFailure(RecruitPostFailureReason.failed),
      );
      await _settle();

      expect(container.list.items.first.favorite, isFalse);
      expect(container.list.favoriteFailure, RecruitPostFailureReason.failed);

      container.viewModel.dismissFavoriteFailure();
      expect(container.list.favoriteFailure, isNull);
    });

    test('없어진 공고는 목록에서 뺀다', () async {
      final (:container, :posts) = await ready();

      unawaited(container.viewModel.toggleFavorite(2));
      posts.favorites.single.reply.completeError(
        const RecruitPostFailure(RecruitPostFailureReason.postMissing),
      );
      await _settle();

      expect(container.list.items.map((post) => post.recruitPostId), [1]);
      expect(container.list.totalCount, 1);
      expect(
        container.list.favoriteFailure,
        RecruitPostFailureReason.postMissing,
      );
    });
  });

  test('화면을 닫은 뒤 도착한 응답은 반영하지 않는다', () async {
    final posts = _Posts();
    final container = ProviderContainer(
      overrides: [recruitPostListRepositoryProvider.overrideWithValue(posts)],
    );
    addTearDown(container.dispose);
    final provider = recruitPostListProvider(RecruitPostListMode.browse);
    final subscription = container.listen(provider, (_, _) {});
    await _settle();

    subscription.close();
    await _settle();
    posts.pages.single.reply.complete(_page([1]));
    await _settle();

    // 다시 열면 새 ViewModel이 처음부터 읽는다.
    container.listen(provider, (_, _) {});
    expect(container.read(provider).items, isEmpty);
  });
}
