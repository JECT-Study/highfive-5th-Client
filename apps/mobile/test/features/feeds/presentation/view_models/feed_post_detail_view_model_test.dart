import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/feeds/data/repositories/feed_repository.dart';
import 'package:highfive/features/feeds/models/feed_comment.dart';
import 'package:highfive/features/feeds/models/feed_failure.dart';
import 'package:highfive/features/feeds/models/feed_post_draft.dart';
import 'package:highfive/features/feeds/presentation/providers/feed_providers.dart';
import 'package:highfive/features/feeds/presentation/view_models/feed_list_view_model.dart';
import 'package:highfive/features/feeds/presentation/view_models/feed_post_detail_view_model.dart';

import '../../../../helpers/fake_feed_repository.dart';

const _ids = (feedSampleConcertId, 2);

ProviderContainer _container(FakeFeedRepository repository) {
  final container = ProviderContainer(
    overrides: [feedRepositoryProvider.overrideWithValue(repository)],
  );
  addTearDown(container.dispose);
  return container;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

FakeFeedRepository _repository() =>
    FakeFeedRepository([feedPostSample(2, reactions: 5)])
      ..comments[2] = [feedCommentSample(1), feedCommentSample(2, mine: true)];

void main() {
  final provider = feedPostDetailProvider(_ids);

  test('글과 댓글(오래된 순, 전체 수)을 읽는다', () async {
    final container = _container(_repository());
    container.listen(provider, (_, _) {});
    await _settle();

    final state = container.read(provider);
    expect(state.post!.feedId, 2);
    expect(state.post!.reactionCount, 5);
    expect([for (final comment in state.comments!) comment.commentId], [1, 2]);
    expect(state.commentCount, 2);
  });

  test('지워진 글이면 삭제된 글로 보인다', () async {
    final container = _container(FakeFeedRepository([]));
    container.listen(provider, (_, _) {});
    await _settle();
    expect(container.read(provider).loadFailure, FeedFailureReason.postMissing);
  });

  test('댓글은 다음 페이지를 이어 붙이고, 실패하면 다시 시도한다', () async {
    final repository = FakeFeedRepository([feedPostSample(2)], pageSize: 2)
      ..comments[2] = [for (var id = 1; id <= 3; id++) feedCommentSample(id)];
    final container = _container(repository);
    container.listen(provider, (_, _) {});
    await _settle();
    final notifier = container.read(provider.notifier);
    expect(container.read(provider).comments, hasLength(2));
    expect(container.read(provider).commentCount, 3);

    repository.readFailure = const FeedFailure(FeedFailureReason.failed);
    await notifier.loadMoreComments();
    expect(container.read(provider).commentsFailed, isTrue);

    repository.readFailure = null;
    await notifier.retryComments();
    await notifier.loadMoreComments();
    expect(container.read(provider).comments, hasLength(3));
    expect(container.read(provider).commentsHasNext, isFalse);
  });

  test('댓글을 달면 다시 읽어 맨 뒤에 보이고, 열린 피드 카드 수도 바뀐다', () async {
    final repository = _repository();
    final container = _container(repository);
    final list = feedListProvider(feedSampleConcertId);
    container
      ..listen(provider, (_, _) {})
      ..listen(list, (_, _) {});
    await _settle();
    expect(container.read(list).posts!.single.commentCount, 2);

    final posted = await container
        .read(provider.notifier)
        .addComment('  시간 맞춰 갈게요.  ');
    await _settle();

    expect(posted, isTrue);
    expect(repository.calls, ['comment 2 시간 맞춰 갈게요.']);
    final state = container.read(provider);
    expect(state.comments!.last.body, '시간 맞춰 갈게요.');
    expect(state.commentCount, 3);
    expect(container.read(list).posts!.single.commentCount, 3);
  });

  test('빈 댓글은 보내지 않고, 너무 길면 알린다. 보내는 중에는 다시 보내지 않는다', () async {
    final repository = _repository()..gate = Completer();
    final container = _container(repository);
    container.listen(provider, (_, _) {});
    await _settle();
    final notifier = container.read(provider.notifier);

    expect(await notifier.addComment('   '), isFalse);
    expect(
      await notifier.addComment('a' * (FeedComment.bodyMaxLength + 1)),
      isFalse,
    );
    expect(container.read(provider).failure!.reason, FeedFailureReason.invalid);
    notifier.acknowledge();

    final first = notifier.addComment('하나');
    expect(container.read(provider).sendingComment, isTrue);
    expect(await notifier.addComment('둘'), isFalse);
    repository.gate!.complete();
    expect(await first, isTrue);
    expect(repository.calls, ['comment 2 하나']);
  });

  test('서버가 댓글을 받지 않으면(금지어 등) 서버 문구를 남기고 입력은 그대로 둔다', () async {
    final repository = _repository()
      ..failure = const FeedFailure(
        FeedFailureReason.invalid,
        serverReasons: {FeedPostField.body: '사용할 수 없는 단어가 포함돼 있어요'},
      );
    final container = _container(repository);
    container.listen(provider, (_, _) {});
    await _settle();

    final posted = await container.read(provider.notifier).addComment('나쁜 말');

    expect(posted, isFalse);
    final failure = container.read(provider).failure!;
    expect(failure.action, FeedDetailAction.comment);
    expect(failure.message, '사용할 수 없는 단어가 포함돼 있어요');
    expect(container.read(provider).sendingComment, isFalse);
  });

  test('내 댓글을 지우면 목록과 수에서 빠진다. 이미 지워졌어도 뺀다', () async {
    final repository = _repository();
    final container = _container(repository);
    container.listen(provider, (_, _) {});
    await _settle();
    final notifier = container.read(provider.notifier);

    await notifier.deleteComment(container.read(provider).comments!.last);
    expect(repository.calls, ['deleteComment 2 2']);
    expect(container.read(provider).comments, hasLength(1));
    expect(container.read(provider).commentCount, 1);

    repository.failure = const FeedFailure(FeedFailureReason.commentMissing);
    await notifier.deleteComment(container.read(provider).comments!.single);
    expect(container.read(provider).comments, isEmpty);
    expect(container.read(provider).commentCount, 0);
    expect(
      container.read(provider).failure!.reason,
      FeedFailureReason.commentMissing,
    );
  });

  test('공지로 올리면 글을 다시 읽어 공지로 보인다', () async {
    final repository = _repository();
    final container = _container(repository);
    container.listen(provider, (_, _) {});
    await _settle();

    await container.read(provider.notifier).setNotice(notice: true);
    await _settle();

    expect(repository.calls, ['update 2']);
    expect(container.read(provider).post!.isNotice, isTrue);
    expect(container.read(provider).busy, isFalse);
  });

  test('수정 화면에서 이 글을 고치면 다시 읽고, 다른 글이 바뀌면 읽지 않는다', () async {
    final repository = _repository();
    final container = _container(repository);
    container.listen(provider, (_, _) {});
    await _settle();
    final reads = repository.reads.length;

    repository.emit(const FeedPostsChanged(feedSampleConcertId, feedId: 3));
    await _settle();
    expect(repository.reads, hasLength(reads));

    repository.emit(const FeedPostsChanged(feedSampleConcertId, feedId: 2));
    await _settle();
    expect(repository.reads.last, 'detail 2');
  });

  test('글을 지우면 닫히고 다시 읽지 않는다', () async {
    final repository = _repository();
    final container = _container(repository);
    container.listen(provider, (_, _) {});
    await _settle();
    final reads = repository.reads.length;

    await container.read(provider.notifier).delete();
    await _settle();

    expect(repository.calls, ['delete 2']);
    expect(container.read(provider).deleted, isTrue);
    expect(repository.reads, hasLength(reads));
  });

  test('응답 전에 화면을 닫아도 댓글은 올라가고 열린 피드 카드에 반영된다', () async {
    final repository = _repository()..gate = Completer();
    final container = _container(repository);
    final list = feedListProvider(feedSampleConcertId);
    container.listen(list, (_, _) {});
    final subscription = container.listen(provider, (_, _) {});
    await _settle();

    final posted = container.read(provider.notifier).addComment('늦은 댓글');
    subscription.close();
    await _settle();
    expect(container.exists(provider), isFalse);

    repository.gate!.complete();
    expect(await posted, isTrue);
    await _settle();
    expect(container.read(list).posts!.single.commentCount, 3);
  });
}
