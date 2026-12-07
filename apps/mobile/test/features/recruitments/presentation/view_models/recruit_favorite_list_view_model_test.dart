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

  Future<List<RecruitPostSummary>> Function() list = () async =>
      FakeRecruitFavoriteRepository.samples(today: DateTime(2026, 12, 1));
  final Future<void> Function() write;
  final calls = <String>[];

  @override
  Future<RecruitPostPage> fetchFavorites({required int page}) async {
    calls.add('fetch');
    final items = await list();
    return (items: items, hasNext: false, totalCount: items.length);
  }

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) {
    calls.add('favorite $recruitPostId $favorite');
    return write();
  }
}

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
      ..list = () async =>
          throw const RecruitPostFailure(RecruitPostFailureReason.failed);
    final container = await _open(favorites);
    expect(_state(container).status, RecruitFavoriteListStatus.failed);

    favorites.list = () async => const [];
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
      'fetch',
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

    expect(favorites.calls, ['fetch', 'favorite -990201 false']);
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
}
