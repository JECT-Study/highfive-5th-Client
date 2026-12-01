import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_detail.dart';
import 'package:highfive/features/recruitments/models/recruit_post_draft.dart';
import 'package:highfive/features/recruitments/models/recruit_post_editable.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';
import 'package:highfive/features/recruitments/models/recruit_post_summary.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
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
    final list = FakeRecruitPostListRepository(
      posts: [
        RecruitPostSummary(
          recruitPostId: 5,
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
        ),
      ],
    );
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
}
