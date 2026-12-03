import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/data/repositories/concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_recruit_post_providers.dart';
import 'package:highfive/features/performances/presentation/view_models/concert_recruit_post_view_model.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_detail.dart';
import 'package:highfive/features/recruitments/models/recruit_post_draft.dart';
import 'package:highfive/features/recruitments/models/recruit_post_editable.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';

/// 마감·삭제 요청을 기록한다. [respond]가 서버 처리와 응답을 흉내 낸다.
class _Posts implements RecruitPostRepository {
  _Posts(this.respond);

  final Future<void> Function() respond;
  final calls = <(String, int)>[];

  @override
  Future<void> close(int recruitPostId) {
    calls.add(('close', recruitPostId));
    return respond();
  }

  @override
  Future<void> delete(int recruitPostId) {
    calls.add(('delete', recruitPostId));
    return respond();
  }

  @override
  Future<int> create(int concertId, RecruitPostDraft draft) =>
      throw UnimplementedError();

  @override
  Future<RecruitPostEditable> fetchEditable(int recruitPostId) =>
      throw UnimplementedError();

  @override
  Future<RecruitPostDetail> fetchDetail(int recruitPostId) =>
      throw UnimplementedError();

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) =>
      throw UnimplementedError();

  @override
  Future<void> update(int recruitPostId, RecruitPostDraft draft) =>
      throw UnimplementedError();
}

class _Details implements ConcertRepository {
  int fetches = 0;

  @override
  Future<ConcertDetail> fetchDetail(int concertId) async {
    fetches++;
    return FakeConcertRepository.sample;
  }
}

({ProviderContainer container, _Details details}) _open(_Posts posts) {
  final details = _Details();
  final container = ProviderContainer(
    overrides: [
      concertRecruitPostRepositoryProvider.overrideWithValue(posts),
      concertRepositoryProvider.overrideWithValue(details),
    ],
  );
  addTearDown(container.dispose);
  container
    ..listen(concertDetailProvider(12), (_, _) {})
    ..listen(concertRecruitPostProvider(12), (_, _) {});
  return (container: container, details: details);
}

void main() {
  test('마감하면 공연 상세를 다시 읽어 모집 현황을 바꾼다', () async {
    final posts = _Posts(() async {});
    final (:container, :details) = _open(posts);
    await container.read(concertDetailProvider(12).future);

    await container.read(concertRecruitPostProvider(12).notifier).close(5);
    await container.read(concertDetailProvider(12).future);

    expect(posts.calls, [('close', 5)]);
    expect(
      container.read(concertRecruitPostProvider(12)).done,
      ConcertRecruitPostCommand.close,
    );
    expect(details.fetches, 2);
  });

  test('보내는 중에는 다른 명령을 받지 않는다', () async {
    final response = Completer<void>();
    final posts = _Posts(() => response.future);
    final (:container, details: _) = _open(posts);
    final viewModel = container.read(concertRecruitPostProvider(12).notifier);

    final first = viewModel.delete(5);
    await viewModel.delete(5);
    await viewModel.close(5);
    response.complete();
    await first;

    expect(posts.calls, [('delete', 5)]);
  });

  test('이미 삭제된 공고면 이유를 남기고 공연 상세를 다시 읽는다', () async {
    final posts = _Posts(
      () async =>
          throw const RecruitPostFailure(RecruitPostFailureReason.postMissing),
    );
    final (:container, :details) = _open(posts);
    await container.read(concertDetailProvider(12).future);

    await container.read(concertRecruitPostProvider(12).notifier).delete(5);
    await container.read(concertDetailProvider(12).future);

    expect(
      container.read(concertRecruitPostProvider(12)).failure,
      RecruitPostFailureReason.postMissing,
    );
    expect(details.fetches, 2);
  });

  test('그 밖의 실패는 다시 누를 수 있게 둔다', () async {
    var attempt = 0;
    final posts = _Posts(() async {
      if (attempt++ == 0) throw Exception('연결 끊김');
    });
    final (:container, details: _) = _open(posts);
    final viewModel = container.read(concertRecruitPostProvider(12).notifier);

    await viewModel.close(5);
    expect(
      container.read(concertRecruitPostProvider(12)).failure,
      RecruitPostFailureReason.failed,
    );
    viewModel.acknowledge();
    await viewModel.close(5);

    expect(posts.calls, hasLength(2));
  });
}
