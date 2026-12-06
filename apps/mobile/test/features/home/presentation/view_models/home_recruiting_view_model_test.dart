import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/home/presentation/providers/home_providers.dart';
import 'package:highfive/features/home/presentation/view_models/home_recruiting_view_model.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_list_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_filter.dart';
import 'package:highfive/features/recruitments/models/recruit_post_summary.dart';

/// 요청마다 [Completer]를 남겨 테스트가 응답 순서를 정한다.
class _Posts implements RecruitPostListRepository {
  final pages =
      <
        ({RecruitPostFilter filter, int page, Completer<RecruitPostPage> reply})
      >[];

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
  Future<List<RecruitRegion>> fetchRegions() => throw UnimplementedError();

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) =>
      throw UnimplementedError();
}

RecruitPostSummary _post(int id, {bool closed = false}) => RecruitPostSummary(
  recruitPostId: id,
  title: '공연 $id',
  posterImageUrl: null,
  genres: const [],
  region: '서울 마포구',
  closed: closed,
  deadline: null,
  careerLevel: null,
  joinedTeamCount: 0,
  recruitTeamCount: 2,
  favorite: false,
);

RecruitPostPage _page(List<RecruitPostSummary> posts) =>
    (items: posts, hasNext: false, totalCount: posts.length);

({ProviderContainer container, _Posts posts, ProviderSubscription<void> sub})
_open() {
  final posts = _Posts();
  final container = ProviderContainer(
    overrides: [homeRecruitPostRepositoryProvider.overrideWithValue(posts)],
  );
  addTearDown(container.dispose);
  final sub = container.listen(homeRecruitingProvider, (_, _) {});
  return (container: container, posts: posts, sub: sub);
}

extension on ProviderContainer {
  HomeRecruitingState get home => read(homeRecruitingProvider);
}

void main() {
  test('마감 숨김 조건으로 첫 페이지를 읽고, 읽는 동안 섹션을 숨긴다', () async {
    final (:container, :posts, sub: _) = _open();
    await Future<void>.delayed(Duration.zero);

    final request = posts.pages.single;
    expect(request.filter, const RecruitPostFilter(hideClosed: true));
    expect(request.page, 1);
    expect(container.home.status, HomeRecruitingStatus.loading);
    expect(container.home.visible, isFalse);

    request.reply.complete(_page([_post(1), _post(2)]));
    await Future<void>.delayed(Duration.zero);

    expect(container.home.visible, isTrue);
    expect(
      [for (final post in container.home.posts) post.recruitPostId],
      [1, 2],
    );
  });

  test('공고가 없으면 섹션을 숨긴다', () async {
    final (:container, :posts, sub: _) = _open();
    await Future<void>.delayed(Duration.zero);

    posts.pages.single.reply.complete(_page(const []));
    await Future<void>.delayed(Duration.zero);

    expect(container.home.status, HomeRecruitingStatus.ready);
    expect(container.home.visible, isFalse);
  });

  test('마감 공고는 빼고 최대 개수까지만 보인다', () async {
    final (:container, :posts, sub: _) = _open();
    await Future<void>.delayed(Duration.zero);

    posts.pages.single.reply.complete(
      _page([
        _post(0, closed: true),
        for (var id = 1; id <= HomeRecruitingViewModel.maxPosts + 2; id++)
          _post(id),
      ]),
    );
    await Future<void>.delayed(Duration.zero);

    final ids = [for (final post in container.home.posts) post.recruitPostId];
    expect(ids, hasLength(HomeRecruitingViewModel.maxPosts));
    expect(ids, isNot(contains(0)));
  });

  test('처음부터 실패하면 섹션을 숨긴다', () async {
    final (:container, :posts, sub: _) = _open();
    await Future<void>.delayed(Duration.zero);

    posts.pages.single.reply.completeError(Exception('network'));
    await Future<void>.delayed(Duration.zero);

    expect(container.home.status, HomeRecruitingStatus.failed);
    expect(container.home.visible, isFalse);
  });

  test('다시 읽다 실패하면 보이던 카드를 남긴다', () async {
    final (:container, :posts, sub: _) = _open();
    await Future<void>.delayed(Duration.zero);
    posts.pages.single.reply.complete(_page([_post(1)]));
    await Future<void>.delayed(Duration.zero);

    final refreshing = container
        .read(homeRecruitingProvider.notifier)
        .refresh();
    posts.pages.last.reply.completeError(Exception('network'));
    await refreshing;

    expect(container.home.visible, isTrue);
    expect(container.home.posts.single.recruitPostId, 1);
  });

  test('이전 요청의 늦은 응답은 버린다', () async {
    final (:container, :posts, sub: _) = _open();
    await Future<void>.delayed(Duration.zero);
    final first = posts.pages.single;

    final refreshing = container
        .read(homeRecruitingProvider.notifier)
        .refresh();
    posts.pages.last.reply.complete(_page([_post(2)]));
    await refreshing;
    first.reply.complete(_page([_post(1)]));
    await Future<void>.delayed(Duration.zero);

    expect(container.home.posts.single.recruitPostId, 2);
  });

  test('홈을 떠난 뒤(로그아웃 포함) 온 응답은 반영하지 않는다', () async {
    final (:container, :posts, :sub) = _open();
    await Future<void>.delayed(Duration.zero);
    final late = posts.pages.single;

    sub.close();
    await Future<void>.delayed(Duration.zero);
    late.reply.complete(_page([_post(1)]));
    await Future<void>.delayed(Duration.zero);

    // 버려진 뒤 다시 열면 새 요청부터 시작하고 이전 응답은 보이지 않는다.
    expect(container.home.status, HomeRecruitingStatus.loading);
    expect(container.home.posts, isEmpty);
  });
}
