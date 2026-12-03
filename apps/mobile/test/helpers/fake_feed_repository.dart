import 'dart:async';

import 'package:highfive/features/feeds/data/repositories/feed_repository.dart';
import 'package:highfive/features/feeds/models/feed_comment.dart';
import 'package:highfive/features/feeds/models/feed_failure.dart';
import 'package:highfive/features/feeds/models/feed_post.dart';
import 'package:highfive/features/feeds/models/feed_post_draft.dart';

const feedSampleConcertId = 5;

FeedPost feedPostSample(
  int feedId, {
  bool notice = false,
  bool mine = true,
  FeedVisibility visibility = FeedVisibility.all,
  int reactions = 0,
  DateTime? createdAt,
}) => FeedPost(
  feedId: feedId,
  concertId: feedSampleConcertId,
  author: const FeedAuthor(nickname: '코코'),
  isMine: mine,
  isNotice: notice,
  visibility: visibility,
  bands: const [],
  title: '제목 $feedId',
  body: '본문',
  createdAt: createdAt ?? DateTime(2026, 12, 3),
  reactionCount: reactions,
);

/// 메모리 목록과 호출 기록. [gate]가 있으면 쓰기 요청이 그 Future를 기다린다.
class FakeFeedRepository implements FeedRepository {
  FakeFeedRepository(this.posts);

  List<FeedPost> posts;
  final calls = <String>[];
  final _changes = StreamController<int>.broadcast();
  FeedFailure? failure;
  Completer<void>? gate;
  FeedPostDraft? lastDraft;
  List<FeedBand>? lastBands;

  Future<void> _write(String call) async {
    calls.add(call);
    await gate?.future;
    if (failure case final failure?) throw failure;
  }

  @override
  Stream<int> get changes => _changes.stream;

  @override
  Future<List<FeedPost>> fetchFeed(int concertId) async => posts;

  @override
  Future<int> create(
    int concertId,
    FeedPostDraft draft, {
    required List<FeedBand> bands,
  }) async {
    lastDraft = draft;
    lastBands = bands;
    await _write('create');
    posts = [feedPostSample(99), ...posts];
    _changes.add(concertId);
    return 99;
  }

  @override
  Future<void> update(
    FeedPost post,
    FeedPostDraft draft, {
    required List<FeedBand> bands,
  }) async {
    lastDraft = draft;
    await _write('update ${post.feedId}');
    posts = [
      for (final item in posts)
        item.feedId == post.feedId
            ? item.copyWith(isNotice: draft.isNotice, title: draft.title)
            : item,
    ];
    _changes.add(post.concertId);
  }

  @override
  Future<void> delete(FeedPost post) async {
    await _write('delete ${post.feedId}');
    posts = [
      for (final item in posts)
        if (item.feedId != post.feedId) item,
    ];
    _changes.add(post.concertId);
  }

  @override
  Future<FeedPost> setReaction(FeedPost post, {required bool reacted}) async {
    await _write('reaction ${post.feedId} $reacted');
    return post.copyWith(reacted: reacted, reactionCount: 10);
  }

  @override
  Future<FeedCommentPage> fetchComments(int feedId, {required int page}) =>
      throw UnimplementedError();

  @override
  Future<int> createComment(int feedId, String body) =>
      throw UnimplementedError();

  @override
  Future<void> deleteComment(int feedId, int commentId) =>
      throw UnimplementedError();
}
