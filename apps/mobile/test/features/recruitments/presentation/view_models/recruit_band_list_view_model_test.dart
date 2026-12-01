import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_list_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_band_summary.dart';
import 'package:highfive/features/recruitments/models/recruit_post_filter.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/view_models/recruit_band_list_view_model.dart';
import 'package:highfive/features/recruitments/presentation/view_models/recruit_post_list_view_model.dart';

import '../../fake_recruit_post_list_repository.dart';

RecruitBandSummary _band(int id) => RecruitBandSummary(
  bandId: id,
  name: '밴드 $id',
  profileImageUrl: null,
  genres: const [RecruitGenre.rock],
  careerLabel: '1~3년',
  regionCode: 'SEOUL',
  memberCount: 4,
);

/// 팀 요청마다 [Completer]를 남긴다. 공고 요청은 바로 빈 목록.
class _Bands extends FakeRecruitPostListRepository {
  final replies =
      <
        ({RecruitPostFilter filter, int page, Completer<RecruitBandPage> reply})
      >[];

  @override
  Future<RecruitBandPage> fetchBandPage(
    RecruitPostFilter filter, {
    required int page,
  }) {
    final reply = Completer<RecruitBandPage>();
    replies.add((filter: filter, page: page, reply: reply));
    return reply.future;
  }
}

RecruitBandPage _page(List<int> ids, {bool hasNext = false}) => (
  items: [for (final id in ids) _band(id)],
  hasNext: hasNext,
  totalCount: ids.length,
);

Future<void> _settle() => Future<void>.delayed(Duration.zero);

({ProviderContainer container, _Bands bands}) _open(RecruitPostListMode mode) {
  final bands = _Bands();
  final container = ProviderContainer(
    overrides: [recruitPostListRepositoryProvider.overrideWithValue(bands)],
  );
  addTearDown(container.dispose);
  container.listen(recruitBandListProvider(mode), (_, _) {});
  return (container: container, bands: bands);
}

void main() {
  test('공고 탭과 같은 조건으로 팀을 읽고, 조건이 바뀌면 다시 읽는다', () async {
    final (:container, :bands) = _open(RecruitPostListMode.browse);
    await _settle();
    expect(bands.replies.single.filter, const RecruitPostFilter());

    bands.replies.single.reply.complete(_page([1, 2]));
    await _settle();
    final provider = recruitBandListProvider(RecruitPostListMode.browse);
    expect(container.read(provider).totalCount, 2);

    const rock = RecruitPostFilter(genres: {RecruitGenre.rock});
    container
        .read(recruitPostListProvider(RecruitPostListMode.browse).notifier)
        .applyFilter(rock);
    await _settle();

    expect(bands.replies.last.filter, rock);
    expect(container.read(provider).status, RecruitPostListStatus.loading);
  });

  test('이전 조건의 늦은 응답은 버린다', () async {
    final (:container, :bands) = _open(RecruitPostListMode.browse);
    await _settle();
    container
        .read(recruitPostListProvider(RecruitPostListMode.browse).notifier)
        .applyFilter(const RecruitPostFilter(hideClosed: true));
    await _settle();

    bands.replies.last.reply.complete(_page([5]));
    await _settle();
    bands.replies.first.reply.complete(_page([1, 2]));
    await _settle();

    final state = container.read(
      recruitBandListProvider(RecruitPostListMode.browse),
    );
    expect(state.items.map((band) => band.bandId), [5]);
  });

  test('검색 화면은 검색어가 없으면 읽지 않는다', () async {
    final (:container, :bands) = _open(RecruitPostListMode.search);
    await _settle();

    expect(bands.replies, isEmpty);
    expect(
      container
          .read(recruitBandListProvider(RecruitPostListMode.search))
          .status,
      RecruitPostListStatus.idle,
    );
  });

  test('다음 페이지는 한 번만 부르고 이어 붙인다', () async {
    final (:container, :bands) = _open(RecruitPostListMode.browse);
    await _settle();
    bands.replies.single.reply.complete(_page([1], hasNext: true));
    await _settle();
    final viewModel = container.read(
      recruitBandListProvider(RecruitPostListMode.browse).notifier,
    );

    unawaited(viewModel.loadMore());
    unawaited(viewModel.loadMore());
    expect(bands.replies, hasLength(2));

    bands.replies.last.reply.complete(_page([2]));
    await _settle();

    expect(
      container
          .read(recruitBandListProvider(RecruitPostListMode.browse))
          .items
          .map((band) => band.bandId),
      [1, 2],
    );
  });

  test('실패하면 failed, 다시 시도하면 다시 읽는다', () async {
    final (:container, :bands) = _open(RecruitPostListMode.browse);
    await _settle();
    bands.replies.single.reply.completeError(StateError('network'));
    await _settle();
    final provider = recruitBandListProvider(RecruitPostListMode.browse);
    expect(container.read(provider).status, RecruitPostListStatus.failed);

    unawaited(container.read(provider.notifier).refresh());

    expect(bands.replies, hasLength(2));
  });
}
