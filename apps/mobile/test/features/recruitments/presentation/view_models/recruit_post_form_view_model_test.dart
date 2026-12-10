import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_detail.dart';
import 'package:highfive/features/recruitments/models/recruit_post_draft.dart';
import 'package:highfive/features/recruitments/models/recruit_post_editable.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/view_models/recruit_post_form_view_model.dart';

/// 공고 작성 요청. [respond]가 서버 처리와 응답을 흉내 낸다.
class _Posts implements RecruitPostRepository {
  _Posts(this.respond);

  final Future<int> Function() respond;
  final calls = <(int, RecruitPostDraft)>[];

  @override
  Future<int> create(int concertId, RecruitPostDraft draft) {
    calls.add((concertId, draft));
    return respond();
  }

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

  @override
  Future<void> close(int recruitPostId) => throw UnimplementedError();

  @override
  Future<void> delete(int recruitPostId) => throw UnimplementedError();
}

final _today = DateTime(2026, 11, 30);

({ProviderContainer container, RecruitPostCreateViewModel viewModel}) _open(
  _Posts posts,
) {
  final container = ProviderContainer(
    overrides: [
      recruitPostRepositoryProvider.overrideWithValue(posts),
      recruitPostTodayProvider.overrideWithValue(() => _today),
    ],
  );
  addTearDown(container.dispose);
  container.listen(recruitPostCreateProvider(12), (_, _) {});
  return (
    container: container,
    viewModel: container.read(recruitPostCreateProvider(12).notifier),
  );
}

void _fill(RecruitPostCreateViewModel viewModel) => viewModel
  ..selectCareerLevel(RecruitCareerLevel.any)
  ..toggleTeamType(RecruitTeamType.hobby)
  ..setDeadline(DateTime(2026, 12, 5))
  ..setDescription('함께해요');

void main() {
  test('빈 값이면 보내지 않고 고칠 칸을 알린다', () async {
    final posts = _Posts(() async => 5);
    final (:container, :viewModel) = _open(posts);

    await viewModel.submit(performDate: null);

    expect(posts.calls, isEmpty);
    expect(
      container.read(recruitPostCreateProvider(12)).issues.keys,
      RecruitPostField.values,
    );
  });

  test('칸을 고치면 그 칸 안내만 지운다', () async {
    final (:container, :viewModel) = _open(_Posts(() async => 5));
    await viewModel.submit(performDate: null);

    viewModel.toggleTeamType(RecruitTeamType.anyone);

    expect(
      container.read(recruitPostCreateProvider(12)).issues.keys,
      isNot(contains(RecruitPostField.teamTypes)),
    );
    expect(
      container.read(recruitPostCreateProvider(12)).issues,
      contains(RecruitPostField.deadline),
    );
  });

  test('팀 유형은 다시 누르면 빠진다', () {
    final (:container, :viewModel) = _open(_Posts(() async => 5));

    viewModel
      ..toggleTeamType(RecruitTeamType.hobby)
      ..toggleTeamType(RecruitTeamType.active)
      ..toggleTeamType(RecruitTeamType.hobby);

    expect(container.read(recruitPostCreateProvider(12)).draft.teamTypes, {
      RecruitTeamType.active,
    });
  });

  test('마감일이 공연 날짜보다 늦으면 보내지 않는다', () async {
    final posts = _Posts(() async => 5);
    final (:container, :viewModel) = _open(posts);
    _fill(viewModel);

    await viewModel.submit(performDate: DateTime(2026, 12, 4));

    expect(posts.calls, isEmpty);
    expect(container.read(recruitPostCreateProvider(12)).issues, {
      RecruitPostField.deadline: RecruitPostIssue.afterPerformDate,
    });
  });

  test('올리는 중에는 다시 보내지 않고, 성공하면 공고 ID를 남긴다', () async {
    final response = Completer<int>();
    final posts = _Posts(() => response.future);
    final (:container, :viewModel) = _open(posts);
    _fill(viewModel);

    final first = viewModel.submit(performDate: DateTime(2026, 12, 20));
    expect(container.read(recruitPostCreateProvider(12)).submitting, isTrue);
    await viewModel.submit(performDate: DateTime(2026, 12, 20));
    response.complete(7);
    await first;

    expect(posts.calls, hasLength(1));
    expect(posts.calls.single.$1, 12);
    final state = container.read(recruitPostCreateProvider(12));
    expect(state.recruitPostId, 7);
    expect(state.locked, isTrue);
  });

  test('실패해도 입력값을 남기고 다시 보낼 수 있다', () async {
    var attempt = 0;
    final posts = _Posts(() async {
      if (attempt++ == 0) {
        throw const RecruitPostFailure(RecruitPostFailureReason.failed);
      }
      return 5;
    });
    final (:container, :viewModel) = _open(posts);
    _fill(viewModel);

    await viewModel.submit(performDate: null);
    final failed = container.read(recruitPostCreateProvider(12));
    expect(failed.failure, RecruitPostFailureReason.failed);
    expect(failed.draft.description, '함께해요');

    viewModel.dismissFailure();
    await viewModel.submit(performDate: null);

    expect(posts.calls, hasLength(2));
    expect(container.read(recruitPostCreateProvider(12)).recruitPostId, 5);
  });

  test('서버의 입력칸 문제를 안내로 옮긴다', () async {
    final (:container, :viewModel) = _open(
      _Posts(
        () async => throw const RecruitPostFailure(
          RecruitPostFailureReason.invalid,
          issues: {RecruitPostField.description: RecruitPostIssue.rejected},
          serverReasons: {RecruitPostField.description: '서버 문구'},
        ),
      ),
    );
    _fill(viewModel);

    await viewModel.submit(performDate: null);

    final state = container.read(recruitPostCreateProvider(12));
    expect(state.issues, {
      RecruitPostField.description: RecruitPostIssue.rejected,
    });
    expect(state.serverReasons, {RecruitPostField.description: '서버 문구'});
  });

  test('화면을 닫은 뒤 도착한 응답은 버린다', () async {
    final response = Completer<int>();
    final container = ProviderContainer(
      overrides: [
        recruitPostRepositoryProvider.overrideWithValue(
          _Posts(() => response.future),
        ),
        recruitPostTodayProvider.overrideWithValue(() => _today),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(
      recruitPostCreateProvider(12),
      (_, _) {},
    );
    final viewModel = container.read(recruitPostCreateProvider(12).notifier);
    _fill(viewModel);
    final pending = viewModel.submit(performDate: null);

    subscription.close();
    await container.pump();
    response.complete(5);

    await expectLater(pending, completes);
  });

  test('수정은 읽은 공고로 폼을 채우고 같은 공고 ID로 PUT 한다', () async {
    final updates = <(int, RecruitPostDraft)>[];
    final editable = RecruitPostEditable(
      recruitPostId: 5,
      closed: false,
      draft: RecruitPostDraft(
        careerLevel: RecruitCareerLevel.any,
        teamTypes: const {RecruitTeamType.hobby},
        deadline: DateTime(2026, 12, 5),
        description: '처음 소개',
      ),
      performDate: null,
    );
    final container = ProviderContainer(
      overrides: [
        recruitPostRepositoryProvider.overrideWithValue(
          _Editing(editable, updates),
        ),
        recruitPostTodayProvider.overrideWithValue(() => _today),
      ],
    );
    addTearDown(container.dispose);
    container.listen(recruitPostEditableProvider(5), (_, _) {});
    await container.read(recruitPostEditableProvider(5).future);
    container.listen(recruitPostEditProvider(5), (_, _) {});
    final viewModel = container.read(recruitPostEditProvider(5).notifier);

    expect(
      container.read(recruitPostEditProvider(5)).draft.description,
      '처음 소개',
    );
    viewModel.setDescription('바꾼 소개');
    await viewModel.submit(performDate: null);

    expect(updates.single.$1, 5);
    expect(updates.single.$2.description, '바꾼 소개');
    expect(container.read(recruitPostEditProvider(5)).recruitPostId, 5);
  });
}

/// 수정 화면용 저장소: 공고 하나를 돌려주고 PUT을 기록한다.
class _Editing extends _Posts {
  _Editing(this.editable, this.updates) : super(() async => 0);

  final RecruitPostEditable editable;
  final List<(int, RecruitPostDraft)> updates;

  @override
  Future<RecruitPostEditable> fetchEditable(int recruitPostId) async =>
      editable;

  @override
  Future<void> update(int recruitPostId, RecruitPostDraft draft) async =>
      updates.add((recruitPostId, draft));
}
