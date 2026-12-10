import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_favorite_repository.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_list_repository.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_detail.dart';
import 'package:highfive/features/recruitments/models/recruit_post_draft.dart';
import 'package:highfive/features/recruitments/models/recruit_post_editable.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';
import 'package:highfive/features/recruitments/models/recruit_post_summary.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/view_models/recruit_favorite_list_view_model.dart';
import 'package:highfive/features/recruitments/presentation/view_models/recruit_post_detail_view_model.dart';
import 'package:highfive/features/recruitments/presentation/view_models/recruit_post_list_view_model.dart';

import '../../../../helpers/recruit_post_detail_sample.dart';
import '../../fake_recruit_post_list_repository.dart';

/// 요청을 기록한다. [detail]·[write]가 서버 응답을 흉내 낸다.
class _Posts implements RecruitPostRepository {
  _Posts({required this.detail, Future<void> Function()? write})
    : write = write ?? (() async {});

  Future<RecruitPostDetail> Function() detail;
  final Future<void> Function() write;
  final calls = <String>[];

  @override
  Future<RecruitPostDetail> fetchDetail(int recruitPostId) {
    calls.add('fetch $recruitPostId');
    return detail();
  }

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) {
    calls.add('favorite $recruitPostId $favorite');
    return write();
  }

  @override
  Future<void> close(int recruitPostId) {
    calls.add('close $recruitPostId');
    return write();
  }

  @override
  Future<void> delete(int recruitPostId) {
    calls.add('delete $recruitPostId');
    return write();
  }

  @override
  Future<int> create(int concertId, RecruitPostDraft draft) =>
      throw UnimplementedError();

  @override
  Future<RecruitPostEditable> fetchEditable(int recruitPostId) =>
      throw UnimplementedError();

  @override
  Future<void> update(int recruitPostId, RecruitPostDraft draft) =>
      throw UnimplementedError();
}

/// 저장한 공고 저장소. 바로 응답하고 읽은 횟수·보낸 찜을 기록한다.
class _Favorites implements RecruitFavoriteRepository {
  _Favorites(this.posts);

  List<RecruitPostSummary> posts;
  var fetches = 0;
  final sent = <String>[];

  @override
  Future<RecruitPostPage> fetchFavorites({required int page}) async {
    fetches++;
    return (items: posts, hasNext: false, totalCount: posts.length);
  }

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) async =>
      sent.add('favorite $recruitPostId $favorite');
}

/// 목록 카드 하나 (공고 [id], 찜 안 함).
RecruitPostSummary _summary(int id) => RecruitPostSummary(
  recruitPostId: id,
  title: '소음공장 합동공연',
  posterImageUrl: null,
  genres: const [RecruitGenre.rock],
  region: '서울 마포구',
  closed: false,
  deadline: null,
  careerLevel: RecruitCareerLevel.any,
  joinedTeamCount: 2,
  recruitTeamCount: 3,
  favorite: false,
);

/// 목록(팀 모집 탭)과 상세를 같이 연다. 상세 구독만 따로 닫을 수 있다.
Future<
  ({
    ProviderContainer container,
    ProviderSubscription<RecruitPostDetailState> detail,
    ProviderSubscription<RecruitPostListState> browse,
  })
>
_openWithList(_Posts posts) async {
  final container = ProviderContainer(
    overrides: [
      recruitPostRepositoryProvider.overrideWithValue(posts),
      recruitPostListRepositoryProvider.overrideWithValue(
        FakeRecruitPostListRepository(posts: [_summary(5)]),
      ),
    ],
  );
  addTearDown(container.dispose);
  final browse = container.listen(
    recruitPostListProvider(RecruitPostListMode.browse),
    (_, _) {},
  );
  final detail = container.listen(recruitPostDetailProvider(5), (_, _) {});
  await pumpEventQueue();
  return (container: container, detail: detail, browse: browse);
}

bool _listFavorite(ProviderContainer container) => container
    .read(recruitPostListProvider(RecruitPostListMode.browse))
    .items
    .single
    .favorite;

ProviderContainer _open(_Posts posts) {
  final container = ProviderContainer(
    overrides: [recruitPostRepositoryProvider.overrideWithValue(posts)],
  );
  addTearDown(container.dispose);
  container.listen(recruitPostDetailProvider(5), (_, _) {});
  return container;
}

/// 첫 읽기가 끝날 때까지 기다린다.
Future<RecruitPostDetailState> _loaded(ProviderContainer container) async {
  await pumpEventQueue();
  return container.read(recruitPostDetailProvider(5));
}

void main() {
  test('열면 공고를 읽는다', () async {
    final posts = _Posts(detail: () async => recruitPostDetailSample());
    final container = _open(posts);

    expect(container.read(recruitPostDetailProvider(5)).loading, isTrue);
    final state = await _loaded(container);

    expect(posts.calls, ['fetch 5']);
    expect(state.post?.concert.title, '소음공장 합동공연');
  });

  test('읽지 못하면 이유를 남기고, 다시 시도하면 다시 읽는다', () async {
    final posts = _Posts(
      detail: () async =>
          throw const RecruitPostFailure(RecruitPostFailureReason.postMissing),
    );
    final container = _open(posts);

    expect(
      (await _loaded(container)).loadFailure,
      RecruitPostFailureReason.postMissing,
    );

    posts.detail = () async => recruitPostDetailSample();
    await container.read(recruitPostDetailProvider(5).notifier).reload();

    final state = container.read(recruitPostDetailProvider(5));
    expect(state.loadFailure, isNull);
    expect(state.post, isNotNull);
  });

  test('찜은 응답 전에 바뀌어 보이고, 보내는 중에는 다시 누를 수 없다', () async {
    final response = Completer<void>();
    final posts = _Posts(
      detail: () async => recruitPostDetailSample(),
      write: () => response.future,
    );
    final container = _open(posts);
    await _loaded(container);
    final viewModel = container.read(recruitPostDetailProvider(5).notifier);

    final first = viewModel.toggleFavorite();
    expect(container.read(recruitPostDetailProvider(5)).post?.favorite, isTrue);
    await viewModel.toggleFavorite();
    response.complete();
    await first;

    expect(posts.calls, ['fetch 5', 'favorite 5 true']);
    expect(container.read(recruitPostDetailProvider(5)).post?.favorite, isTrue);
  });

  test('찜이 실패하면 되돌리고 안내를 한 번 남긴다', () async {
    final posts = _Posts(
      detail: () async => recruitPostDetailSample(favorite: true),
      write: () async => throw Exception('연결 끊김'),
    );
    final container = _open(posts);
    await _loaded(container);
    final viewModel = container.read(recruitPostDetailProvider(5).notifier);

    await viewModel.toggleFavorite();

    var state = container.read(recruitPostDetailProvider(5));
    expect(state.post?.favorite, isTrue);
    expect(state.failure?.command, RecruitPostDetailCommand.favorite);
    expect(state.failure?.reason, RecruitPostFailureReason.failed);

    viewModel.acknowledge();
    state = container.read(recruitPostDetailProvider(5));
    expect(state.failure, isNull);
  });

  test('마감하면 다시 읽어 마감 상태를 보인다', () async {
    var closed = false;
    final posts = _Posts(
      detail: () async => recruitPostDetailSample(closed: closed),
      write: () async => closed = true,
    );
    final container = _open(posts);
    await _loaded(container);

    await container.read(recruitPostDetailProvider(5).notifier).close();

    expect(posts.calls, ['fetch 5', 'close 5', 'fetch 5']);
    expect(container.read(recruitPostDetailProvider(5)).post?.closed, isTrue);
  });

  test('삭제하면 화면이 돌아가도록 알린다', () async {
    final posts = _Posts(detail: () async => recruitPostDetailSample());
    final container = _open(posts);
    await _loaded(container);

    await container.read(recruitPostDetailProvider(5).notifier).delete();

    expect(posts.calls, ['fetch 5', 'delete 5']);
    expect(container.read(recruitPostDetailProvider(5)).deleted, isTrue);
  });

  test('마감·삭제를 보내는 중에는 다른 명령을 받지 않는다', () async {
    final response = Completer<void>();
    final posts = _Posts(
      detail: () async => recruitPostDetailSample(),
      write: () => response.future,
    );
    final container = _open(posts);
    await _loaded(container);
    final viewModel = container.read(recruitPostDetailProvider(5).notifier);

    final first = viewModel.delete();
    await viewModel.delete();
    await viewModel.close();
    await viewModel.toggleFavorite();
    response.complete();
    await first;

    expect(posts.calls, ['fetch 5', 'delete 5']);
  });

  test('이미 마감된 공고라 실패하면 이유를 남기고 다시 읽는다', () async {
    final posts = _Posts(
      detail: () async => recruitPostDetailSample(),
      write: () async =>
          throw const RecruitPostFailure(RecruitPostFailureReason.postClosed),
    );
    final container = _open(posts);
    await _loaded(container);

    await container.read(recruitPostDetailProvider(5).notifier).close();

    expect(posts.calls, ['fetch 5', 'close 5', 'fetch 5']);
    expect(
      container.read(recruitPostDetailProvider(5)).failure?.reason,
      RecruitPostFailureReason.postClosed,
    );
  });

  test('찜을 바꾸면 뒤에 열린 목록 카드도 같은 값이 된다', () async {
    final posts = _Posts(detail: () async => recruitPostDetailSample());
    final list = FakeRecruitPostListRepository(posts: [_summary(5)]);
    final container = ProviderContainer(
      overrides: [
        recruitPostRepositoryProvider.overrideWithValue(posts),
        recruitPostListRepositoryProvider.overrideWithValue(list),
      ],
    );
    addTearDown(container.dispose);
    final browse = recruitPostListProvider(RecruitPostListMode.browse);
    container
      ..listen(browse, (_, _) {})
      ..listen(recruitPostDetailProvider(5), (_, _) {});
    await pumpEventQueue();

    await container
        .read(recruitPostDetailProvider(5).notifier)
        .toggleFavorite();

    expect(container.read(browse).items.single.favorite, isTrue);
    // 목록 쪽은 서버에 다시 보내지 않는다.
    expect(list.favorites, isEmpty);
    // 열려 있지 않은 검색 목록은 만들지 않는다.
    expect(
      container.exists(recruitPostListProvider(RecruitPostListMode.search)),
      isFalse,
    );
  });

  test('찜을 누르고 응답 전에 상세를 닫아도, 성공하면 목록은 찜한 채 남는다', () async {
    final response = Completer<void>();
    final posts = _Posts(
      detail: () async => recruitPostDetailSample(),
      write: () => response.future,
    );
    final (:container, :detail, browse: _) = await _openWithList(posts);

    final sending = container
        .read(recruitPostDetailProvider(5).notifier)
        .toggleFavorite();
    // 상세 화면을 닫는다(목록은 그대로 열려 있다).
    detail.close();
    await pumpEventQueue();
    expect(container.exists(recruitPostDetailProvider(5)), isFalse);

    response.complete();
    await sending;

    expect(_listFavorite(container), isTrue);
  });

  test('상세를 닫은 뒤 실패하면 목록도 원래대로 되돌린다', () async {
    final response = Completer<void>();
    final posts = _Posts(
      detail: () async => recruitPostDetailSample(),
      write: () => response.future,
    );
    final (:container, :detail, browse: _) = await _openWithList(posts);

    final sending = container
        .read(recruitPostDetailProvider(5).notifier)
        .toggleFavorite();
    expect(_listFavorite(container), isTrue);
    detail.close();
    await pumpEventQueue();

    response.completeError(Exception('연결 끊김'));
    await sending;

    expect(_listFavorite(container), isFalse);
  });

  test('응답 전에 목록이 사라지면(계정 전환) 늦은 응답은 버린다', () async {
    final response = Completer<void>();
    final posts = _Posts(
      detail: () async => recruitPostDetailSample(),
      write: () => response.future,
    );
    final (:container, :detail, :browse) = await _openWithList(posts);

    final sending = container
        .read(recruitPostDetailProvider(5).notifier)
        .toggleFavorite();
    detail.close();
    browse.close();
    await pumpEventQueue();
    expect(
      container.exists(recruitPostListProvider(RecruitPostListMode.browse)),
      isFalse,
    );

    // 이전 계정 응답은 네트워크 단에서 취소 오류로 온다. 사라진 목록·상세를 건드리지 않는다.
    response.completeError(Exception('요청 취소'));
    await sending;

    // 새로 연 목록은 서버 값(찜 안 함)으로 시작한다.
    container.listen(
      recruitPostListProvider(RecruitPostListMode.browse),
      (_, _) {},
    );
    await pumpEventQueue();
    expect(_listFavorite(container), isFalse);
  });

  group('마감·삭제를 열린 목록에 옮긴다', () {
    RecruitPostListState listOf(
      ProviderContainer container, [
      RecruitPostListMode mode = RecruitPostListMode.browse,
    ]) => container.read(recruitPostListProvider(mode));

    test('삭제하면 목록에서 빠지고 공고 수가 준다', () async {
      final posts = _Posts(detail: () async => recruitPostDetailSample());
      final (:container, detail: _, browse: _) = await _openWithList(posts);
      expect(listOf(container).items.map((item) => item.recruitPostId), [5]);
      expect(listOf(container).totalCount, 1);

      await container.read(recruitPostDetailProvider(5).notifier).delete();

      expect(listOf(container).items, isEmpty);
      expect(listOf(container).totalCount, 0);
    });

    test('응답 전에 상세가 닫혀도 삭제를 목록에 옮긴다', () async {
      final response = Completer<void>();
      final posts = _Posts(
        detail: () async => recruitPostDetailSample(),
        write: () => response.future,
      );
      final (:container, :detail, browse: _) = await _openWithList(posts);

      final deleting = container
          .read(recruitPostDetailProvider(5).notifier)
          .delete();
      detail.close();
      await pumpEventQueue();
      response.complete();
      await deleting;

      expect(listOf(container).items, isEmpty);
    });

    test('마감하면 카드가 마감으로 바뀌고, 모집 중만 보는 조건이면 빠진다', () async {
      final posts = _Posts(detail: () async => recruitPostDetailSample());
      final (:container, detail: _, browse: _) = await _openWithList(posts);
      final browse = recruitPostListProvider(RecruitPostListMode.browse);

      await container.read(recruitPostDetailProvider(5).notifier).close();
      expect(listOf(container).items.single.closed, isTrue);
      expect(listOf(container).totalCount, 1);

      // 모집 중만 보기로 바꾸고 다시 읽은 목록에서 마감하면 빠진다.
      final list = container.read(browse.notifier);
      list.applyFilter(listOf(container).filter.copyWith(hideClosed: true));
      await pumpEventQueue();
      expect(listOf(container).items.single.closed, isFalse);
      list.applyClosed(5);
      expect(listOf(container).items, isEmpty);
      expect(listOf(container).filter.hideClosed, isTrue);
    });

    test('검색 결과에도 검색어를 둔 채 옮긴다', () async {
      final posts = _Posts(detail: () async => recruitPostDetailSample());
      final (:container, detail: _, browse: _) = await _openWithList(posts);
      container.listen(
        recruitPostListProvider(RecruitPostListMode.search),
        (_, _) {},
      );
      container
          .read(recruitPostListProvider(RecruitPostListMode.search).notifier)
          .search('소음공장');
      await pumpEventQueue();
      expect(listOf(container, RecruitPostListMode.search).items, hasLength(1));

      await container.read(recruitPostDetailProvider(5).notifier).delete();

      final search = listOf(container, RecruitPostListMode.search);
      expect(search.items, isEmpty);
      expect(search.filter.keyword, '소음공장');
    });

    test('이미 지워진 공고라 실패해도 목록에서 뺀다', () async {
      final posts = _Posts(
        detail: () async => recruitPostDetailSample(),
        write: () async => throw const RecruitPostFailure(
          RecruitPostFailureReason.postMissing,
        ),
      );
      final (:container, detail: _, browse: _) = await _openWithList(posts);

      await container.read(recruitPostDetailProvider(5).notifier).close();

      expect(listOf(container).items, isEmpty);
    });
  });

  group('저장한 공고에도 옮긴다', () {
    /// 저장한 공고(공고 5·6, 둘 다 찜)와 상세(공고 5)를 같이 연다.
    Future<({ProviderContainer container, _Favorites favorites})> openSaved(
      _Posts posts,
    ) async {
      final favorites = _Favorites([
        _summary(5).copyWith(favorite: true),
        _summary(6).copyWith(favorite: true),
      ]);
      final container = ProviderContainer(
        overrides: [
          recruitPostRepositoryProvider.overrideWithValue(posts),
          recruitFavoriteRepositoryProvider.overrideWithValue(favorites),
        ],
      );
      addTearDown(container.dispose);
      container
        ..listen(recruitFavoriteListProvider, (_, _) {})
        ..listen(recruitPostDetailProvider(5), (_, _) {});
      await pumpEventQueue();
      return (container: container, favorites: favorites);
    }

    List<(int, bool)> savedOf(ProviderContainer container) => [
      for (final item in container.read(recruitFavoriteListProvider).items)
        (item.recruitPostId, item.closed),
    ];

    test('상세에서 찜을 풀면 바로 빠지고, 저장한 공고 쪽은 서버에 다시 보내지 않는다', () async {
      final posts = _Posts(
        detail: () async => recruitPostDetailSample(favorite: true),
      );
      final (:container, :favorites) = await openSaved(posts);

      await container
          .read(recruitPostDetailProvider(5).notifier)
          .toggleFavorite();

      expect(savedOf(container), [(6, false)]);
      expect(posts.calls, contains('favorite 5 false'));
      expect(favorites.sent, isEmpty);
    });

    test('찜 풀기가 실패하면 저장한 공고를 다시 읽어 되돌린다', () async {
      final posts = _Posts(
        detail: () async => recruitPostDetailSample(favorite: true),
        write: () async =>
            throw const RecruitPostFailure(RecruitPostFailureReason.failed),
      );
      final (:container, :favorites) = await openSaved(posts);
      expect(favorites.fetches, 1);

      await container
          .read(recruitPostDetailProvider(5).notifier)
          .toggleFavorite();
      await pumpEventQueue();

      expect(favorites.fetches, 2);
      expect(savedOf(container), [(5, false), (6, false)]);
    });

    test('마감하면 저장한 공고에 마감으로 남는다', () async {
      final posts = _Posts(detail: () async => recruitPostDetailSample());
      final (:container, favorites: _) = await openSaved(posts);

      await container.read(recruitPostDetailProvider(5).notifier).close();

      expect(savedOf(container), [(5, true), (6, false)]);
    });

    test('삭제하면 저장한 공고에서 빠진다', () async {
      final posts = _Posts(detail: () async => recruitPostDetailSample());
      final (:container, favorites: _) = await openSaved(posts);

      await container.read(recruitPostDetailProvider(5).notifier).delete();

      expect(savedOf(container), [(6, false)]);
    });

    test('저장한 공고가 열려 있지 않으면 만들지 않는다', () async {
      final posts = _Posts(detail: () async => recruitPostDetailSample());
      final container = _open(posts);
      await pumpEventQueue();

      await container.read(recruitPostDetailProvider(5).notifier).delete();

      expect(container.exists(recruitFavoriteListProvider), isFalse);
    });
  });
}
