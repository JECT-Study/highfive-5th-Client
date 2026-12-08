import 'dart:async';

import 'package:highfive/features/feeds/data/repositories/feed_repository.dart';
import 'package:highfive/features/feeds/models/feed_comment.dart';
import 'package:highfive/features/feeds/models/feed_failure.dart';
import 'package:highfive/features/feeds/models/feed_post.dart';
import 'package:highfive/features/feeds/models/feed_post_draft.dart';

const feedSampleConcertId = 5;

/// 상세 응답 모양의 예시 글. 목록에는 [FakeFeedRepository]가 목록 모양으로 바꿔 돌려준다.
FeedPost feedPostSample(
  int feedId, {
  bool notice = false,
  bool mine = true,
  FeedVisibility visibility = FeedVisibility.all,
  int reactions = 0,
  int comments = 0,
  String? title,
  String body = '본문',
  List<FeedImage> images = const [],
  List<FeedAttachment> attachments = const [],
  List<String> linkUrls = const [],
  List<FeedBand> bands = const [],
  DateTime? createdAt,
}) => FeedPost(
  feedId: feedId,
  concertId: feedSampleConcertId,
  author: const FeedAuthor(nickname: '코코'),
  isMine: mine,
  isNotice: notice,
  visibility: visibility,
  bands: bands,
  title: title ?? '제목 $feedId',
  body: body,
  createdAt:
      createdAt ?? DateTime.utc(2026, 12, 3).add(Duration(minutes: feedId)),
  isDetail: true,
  thumbnailUrl: images.firstOrNull?.url,
  images: images,
  attachments: attachments,
  linkUrls: linkUrls,
  reactionCount: reactions,
  commentCount: comments,
);

FeedComment feedCommentSample(int commentId, {bool mine = false}) =>
    FeedComment(
      commentId: commentId,
      body: '시간 맞춰 갈게요 $commentId',
      author: FeedAuthor(nickname: mine ? '나' : '임선우'),
      isMine: mine,
      createdAt: DateTime.utc(2026, 12, 3, 1),
    );

/// 서버처럼 칩·정렬·페이지로 거르는 메모리 저장소와 호출 기록.
/// [gate]가 있으면 쓰기 요청이 그 Future를 기다리고, [failure]가 있으면 쓰기가 실패한다.
/// [readGate]·[readFailure]는 읽기 요청에 같은 일을 한다.
class FakeFeedRepository implements FeedRepository {
  FakeFeedRepository(this.posts, {this.pageSize = 20});

  List<FeedPost> posts;
  final int pageSize;

  /// 글 ID → 댓글 (오래된 순).
  final comments = <int, List<FeedComment>>{};

  /// 우리 팀 칩(TEAM)에 나올 글. 서버는 내 밴드가 쓴 글을 주는데 여기서는 공개 대상으로 흉내 낸다.
  bool Function(FeedPost post) isTeamPost = (post) =>
      post.visibility == FeedVisibility.team;

  /// 쓰기 요청 기록.
  final calls = <String>[];

  /// 읽기 요청 기록.
  final reads = <String>[];
  final _changes = StreamController<FeedChange>.broadcast();
  FeedFailure? failure;
  Completer<void>? gate;
  FeedFailure? readFailure;
  Completer<void>? readGate;
  FeedPostDraft? lastDraft;
  var _nextId = 99;

  Future<void> _write(String call) async {
    calls.add(call);
    await gate?.future;
    if (failure case final failure?) throw failure;
  }

  Future<void> _read(String call) async {
    reads.add(call);
    await readGate?.future;
    if (readFailure case final failure?) throw failure;
  }

  FeedPage<T> _page<T>(List<T> items, int page, int size) {
    final start = (page - 1) * size;
    return FeedPage(
      items: items.skip(start).take(size).toList(),
      hasNext: items.length > start + size,
      totalCount: items.length,
    );
  }

  /// 상세 응답. 서버처럼 요청한 공연 ID를 담는다.
  FeedPost _detail(FeedPost post, int concertId) => FeedPost(
    feedId: post.feedId,
    concertId: concertId,
    author: post.author,
    isMine: post.isMine,
    isNotice: post.isNotice,
    visibility: post.visibility,
    bands: post.bands,
    title: post.title,
    body: post.body,
    createdAt: post.createdAt,
    isDetail: true,
    thumbnailUrl: post.images.firstOrNull?.url,
    images: post.images,
    attachments: post.attachments,
    linkUrls: post.linkUrls,
    reactionCount: post.reactionCount,
    reacted: post.reacted,
  );

  /// 목록 응답은 본문 앞 100자와 대표 사진만 준다.
  FeedPost _listItem(FeedPost post, int concertId) => FeedPost(
    feedId: post.feedId,
    concertId: concertId,
    author: post.author,
    isMine: post.isMine,
    isNotice: post.isNotice,
    visibility: post.visibility,
    bands: post.bands,
    title: post.title,
    body: post.body.length > 100 ? post.body.substring(0, 100) : post.body,
    createdAt: post.createdAt,
    thumbnailUrl: post.images.firstOrNull?.url,
    reactionCount: post.reactionCount,
    reacted: post.reacted,
    commentCount: comments[post.feedId]?.length ?? post.commentCount,
  );

  @override
  Stream<FeedChange> get changes => _changes.stream;

  void emit(FeedChange change) => _changes.add(change);

  @override
  Future<FeedPage<FeedPost>> fetchFeed(
    int concertId, {
    required FeedScope scope,
    required FeedSort sort,
    required int page,
  }) async {
    await _read('feed ${scope.code} ${sort.code} $page');
    final items = [
      for (final post in posts)
        if (!post.isNotice && (scope == FeedScope.all || isTeamPost(post)))
          _listItem(post, concertId),
    ];
    items.sort(
      (a, b) => sort == FeedSort.latest
          ? b.createdAt.compareTo(a.createdAt)
          : a.createdAt.compareTo(b.createdAt),
    );
    return _page(items, page, pageSize);
  }

  @override
  Future<FeedPage<FeedPost>> fetchNotices(
    int concertId, {
    required FeedScope scope,
    required int page,
    required int size,
  }) async {
    reads.add('notices ${scope.code} $page $size');
    final items = [
      for (final post in posts)
        if (post.isNotice && (scope == FeedScope.all || isTeamPost(post)))
          _listItem(post, concertId),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return _page(items, page, size);
  }

  @override
  Future<FeedPost> fetchPost(int concertId, int feedId) async {
    await _read('detail $feedId');
    return _detail(
      posts.firstWhere(
        (post) => post.feedId == feedId,
        orElse: () => throw const FeedFailure(FeedFailureReason.postMissing),
      ),
      concertId,
    );
  }

  @override
  Future<int> create(int concertId, FeedPostDraft draft) async {
    lastDraft = draft;
    await _write('create');
    final feedId = _nextId++;
    posts = [
      feedPostSample(
        feedId,
        title: draft.title,
        body: draft.body,
        notice: draft.isNotice,
        visibility: draft.visibility,
        createdAt: DateTime.utc(2026, 12, 4),
      ),
      ...posts,
    ];
    _changes.add(FeedPostsChanged(concertId));
    return feedId;
  }

  @override
  Future<void> update(FeedPost post, FeedPostDraft draft) async {
    lastDraft = draft;
    await _write('update ${post.feedId}');
    _replace(
      post.feedId,
      (item) => feedPostSample(
        item.feedId,
        title: draft.title,
        body: draft.body,
        notice: draft.isNotice,
        visibility: draft.visibility,
        images: draft.images,
        attachments: draft.attachments,
        linkUrls: draft.linkUrls,
        reactions: item.reactionCount,
        createdAt: item.createdAt,
      ),
    );
    _changes.add(FeedPostsChanged(post.concertId, feedId: post.feedId));
  }

  @override
  Future<void> setNotice(FeedPost post, {required bool notice}) async {
    final detail = await fetchPost(post.concertId, post.feedId);
    await update(detail, detail.toDraft().copyWith(isNotice: notice));
  }

  @override
  Future<void> delete(FeedPost post) async {
    await _write('delete ${post.feedId}');
    posts = [
      for (final item in posts)
        if (item.feedId != post.feedId) item,
    ];
    _changes.add(FeedPostsChanged(post.concertId, feedId: post.feedId));
  }

  @override
  Future<int> setReaction(FeedPost post, {required bool reacted}) async {
    await _write('reaction ${post.feedId} $reacted');
    _replace(
      post.feedId,
      (item) => item.copyWith(reacted: reacted, reactionCount: 10),
    );
    return 10;
  }

  @override
  Future<FeedPage<FeedComment>> fetchComments(
    int feedId, {
    required int page,
  }) async {
    await _read('comments $feedId $page');
    return _page(comments[feedId] ?? const [], page, pageSize);
  }

  @override
  Future<int> createComment(FeedPost post, String body) async {
    await _write('comment ${post.feedId} ${body.trim()}');
    final commentId = _nextId++;
    (comments[post.feedId] ??= []).add(
      FeedComment(
        commentId: commentId,
        body: body.trim(),
        author: const FeedAuthor(nickname: '나'),
        isMine: true,
        createdAt: DateTime.utc(2026, 12, 4),
      ),
    );
    _changes.add(FeedCommentsChanged(post.concertId, post.feedId, 1));
    return commentId;
  }

  @override
  Future<void> deleteComment(FeedPost post, int commentId) async {
    await _write('deleteComment ${post.feedId} $commentId');
    comments[post.feedId]?.removeWhere(
      (comment) => comment.commentId == commentId,
    );
    _changes.add(FeedCommentsChanged(post.concertId, post.feedId, -1));
  }

  void _replace(int feedId, FeedPost Function(FeedPost post) change) {
    posts = [
      for (final item in posts) item.feedId == feedId ? change(item) : item,
    ];
  }
}
