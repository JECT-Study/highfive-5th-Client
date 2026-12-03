import 'dart:async';

import '../../../../core/error/app_exception.dart';
import '../../models/feed_comment.dart';
import '../../models/feed_failure.dart';
import '../../models/feed_post.dart';
import '../../models/feed_post_draft.dart';
import '../dto/feed_error_dto.dart';
import '../dto/feed_write_request_dto.dart';
import '../services/feed_service.dart';

/// 공연 피드 읽기·쓰기 계약. 실패는 [FeedFailure]로 던진다.
abstract interface class FeedRepository {
  /// 글 목록이 바뀐 공연 ID. 목록 화면이 듣고 다시 읽는다.
  Stream<int> get changes;

  /// 공연 피드의 글 (최신 순).
  Future<List<FeedPost>> fetchFeed(int concertId);

  /// [draft]로 글을 쓰고 새 글 ID를 돌려준다. [bands]는 공개 대상 밴드의 이름을 보이려고 넘긴다.
  Future<int> create(
    int concertId,
    FeedPostDraft draft, {
    required List<FeedBand> bands,
  });

  /// 내 글을 [draft]로 통째로 바꾼다.
  Future<void> update(
    FeedPost post,
    FeedPostDraft draft, {
    required List<FeedBand> bands,
  });

  /// 내 글을 지운다. 댓글·하트도 함께 지워진다.
  Future<void> delete(FeedPost post);

  /// 하트를 누르거나 취소하고, 서버가 센 하트 수를 담은 글을 돌려준다.
  Future<FeedPost> setReaction(FeedPost post, {required bool reacted});

  /// 댓글 한 페이지 (오래된 순). [page]는 1부터.
  Future<FeedCommentPage> fetchComments(int feedId, {required int page});

  /// 댓글을 달고 새 댓글 ID를 돌려준다.
  Future<int> createComment(int feedId, String body);

  /// 내 댓글을 지운다. 고치기는 없다.
  Future<void> deleteComment(int feedId, int commentId);
}

/// 글·하트·댓글은 서버에 쓰고, 글 목록은 이 로그인 세션 동안 앱이 기억한다.
///
/// 피드 목록·상세 조회 API가 아직 없어서다 (docs/api/concert-feed.md). 앱이 쓴 글만 목록에 보이고,
/// 다른 사람 글은 [seedSamples]일 때 넣는 예시 글(음수 ID, 서버에 보내지 않음)뿐이다.
/// 조회 API가 생기면 [fetchFeed]만 서버 호출로 바꾼다. 세션이 바뀌면 이 객체를 버린다.
class SessionFeedRepository implements FeedRepository {
  SessionFeedRepository(
    this._service, {
    bool Function(int concertId)? isLocalConcert,
    this.seedSamples = false,
    DateTime Function()? clock,
  }) : _isLocalConcert = isLocalConcert ?? _never,
       _clock = clock ?? DateTime.now;

  static const commentPageSize = 20;

  final FeedService _service;

  /// 서버에 없는 공연(개발용 목업 공연). 이 공연의 글은 서버에 보내지 않는다.
  final bool Function(int concertId) _isLocalConcert;

  /// 공연마다 처음 읽을 때 다른 사람 예시 글을 넣는다. 개발 빌드에서만 켠다.
  final bool seedSamples;
  final DateTime Function() _clock;

  final _posts = <int, List<FeedPost>>{};
  final _localComments = <int, List<FeedComment>>{};
  final _changes = StreamController<int>.broadcast();
  Future<FeedAuthor>? _me;
  var _nextLocalId = -1;

  static bool _never(int concertId) => false;

  @override
  Stream<int> get changes => _changes.stream;

  /// 세션이 끝나 버릴 때 부른다.
  void close() => _changes.close();

  @override
  Future<List<FeedPost>> fetchFeed(int concertId) async =>
      List.unmodifiable(_postsOf(concertId));

  @override
  Future<int> create(
    int concertId,
    FeedPostDraft draft, {
    required List<FeedBand> bands,
  }) async {
    final feedId = _isLocalConcert(concertId)
        ? _nextLocalId--
        : await _call(
            () => _service.create(
              concertId,
              FeedWriteRequestDto.fromDraft(draft),
            ),
          );
    final post = FeedPost(
      feedId: feedId,
      concertId: concertId,
      author: await _author(concertId),
      isMine: true,
      isNotice: draft.isNotice,
      visibility: draft.visibility,
      bands: bands,
      title: draft.title.trim(),
      body: draft.body.trim(),
      createdAt: _clock(),
      photoPaths: draft.photoPaths,
      linkUrls: [for (final url in draft.linkUrls) url.trim()],
      fileNames: draft.fileNames,
    );
    _postsOf(concertId).insert(0, post);
    _emit(concertId);
    return feedId;
  }

  @override
  Future<void> update(
    FeedPost post,
    FeedPostDraft draft, {
    required List<FeedBand> bands,
  }) async {
    if (post.feedId > 0) {
      await _call(
        () =>
            _service.update(post.feedId, FeedWriteRequestDto.fromDraft(draft)),
      );
    }
    _replace(
      post.copyWith(
        isNotice: draft.isNotice,
        visibility: draft.visibility,
        bands: bands,
        title: draft.title.trim(),
        body: draft.body.trim(),
        photoPaths: draft.photoPaths,
        linkUrls: [for (final url in draft.linkUrls) url.trim()],
        fileNames: draft.fileNames,
      ),
    );
    _emit(post.concertId);
  }

  @override
  Future<void> delete(FeedPost post) async {
    if (post.feedId > 0) {
      await _call(() => _service.delete(post.feedId));
    }
    _postsOf(post.concertId).removeWhere((item) => item.feedId == post.feedId);
    _localComments.remove(post.feedId);
    _emit(post.concertId);
  }

  @override
  Future<FeedPost> setReaction(FeedPost post, {required bool reacted}) async {
    final int count;
    if (post.feedId > 0) {
      count = await _call(
        () => _service.setReaction(post.feedId, reacted: reacted),
      );
    } else {
      // 예시 글: 서버처럼 1인 1회로 센다.
      final current = _find(post) ?? post;
      count = current.reacted == reacted
          ? current.reactionCount
          : current.reactionCount + (reacted ? 1 : -1);
    }
    final updated = (_find(post) ?? post).copyWith(
      reacted: reacted,
      reactionCount: count,
    );
    _replace(updated);
    return updated;
  }

  @override
  Future<FeedCommentPage> fetchComments(int feedId, {required int page}) async {
    if (feedId < 0) {
      final comments = _localComments[feedId] ?? const <FeedComment>[];
      final start = (page - 1) * commentPageSize;
      return FeedCommentPage(
        comments: comments.skip(start).take(commentPageSize).toList(),
        page: page,
        hasNext: comments.length > start + commentPageSize,
      );
    }
    return (await _call(
      () => _service.fetchComments(feedId, page: page, size: commentPageSize),
    )).toModel();
  }

  @override
  Future<int> createComment(int feedId, String body) async {
    final post = _findById(feedId);
    final int commentId;
    if (feedId < 0) {
      commentId = _nextLocalId--;
      (_localComments[feedId] ??= []).add(
        FeedComment(
          commentId: commentId,
          body: body.trim(),
          author: await _author(post?.concertId ?? 0),
          isMine: true,
          createdAt: _clock(),
        ),
      );
    } else {
      commentId = await _call(
        () => _service.createComment(feedId, body.trim()),
      );
    }
    _changeCommentCount(post, 1);
    return commentId;
  }

  @override
  Future<void> deleteComment(int feedId, int commentId) async {
    if (feedId < 0) {
      _localComments[feedId]?.removeWhere(
        (comment) => comment.commentId == commentId,
      );
    } else {
      await _call(() => _service.deleteComment(feedId, commentId));
    }
    _changeCommentCount(_findById(feedId), -1);
  }

  List<FeedPost> _postsOf(int concertId) => _posts.putIfAbsent(
    concertId,
    () => seedSamples ? _samples(concertId) : [],
  );

  FeedPost? _find(FeedPost post) =>
      _postsOf(post.concertId)
          .where((item) => item.feedId == post.feedId)
          .firstOrNull;

  FeedPost? _findById(int feedId) => _posts.values
      .expand((posts) => posts)
      .where((post) => post.feedId == feedId)
      .firstOrNull;

  void _replace(FeedPost post) {
    final posts = _postsOf(post.concertId);
    final index = posts.indexWhere((item) => item.feedId == post.feedId);
    if (index >= 0) posts[index] = post;
  }

  void _changeCommentCount(FeedPost? post, int delta) {
    if (post == null) return;
    final count = post.commentCount + delta;
    _replace(post.copyWith(commentCount: count < 0 ? 0 : count));
    _emit(post.concertId);
  }

  void _emit(int concertId) {
    if (!_changes.isClosed) _changes.add(concertId);
  }

  /// 내 닉네임·사진. 한 번만 묻고, 실패하면 다음에 다시 묻는다.
  /// 목업 공연이거나 읽지 못하면 "나"로 보인다 (글은 이미 올라갔으므로 실패로 보지 않는다).
  Future<FeedAuthor> _author(int concertId) async {
    const fallback = FeedAuthor(nickname: '나');
    if (_isLocalConcert(concertId)) return fallback;
    final me = _me ??= _service.fetchMe().then((dto) => dto.toModel());
    try {
      return await me;
    } catch (_) {
      _me = null;
      return fallback;
    }
  }

  Future<T> _call<T>(Future<T> Function() send) async {
    try {
      return await send();
    } on FeedErrorDto catch (error) {
      throw _failureOf(error);
    }
  }

  /// 서버 오류 코드 → 실패 이유 (docs/api/concert-feed.md "에러").
  static FeedFailure _failureOf(FeedErrorDto error) {
    FeedFailure of(FeedFailureReason reason) =>
        FeedFailure(reason, cause: error);
    return switch (error.error) {
      ApiException(code: 'CONCERT_004') => of(FeedFailureReason.postMissing),
      ApiException(code: 'CONCERT_005') => of(FeedFailureReason.commentMissing),
      ApiException(code: 'CONCERT_001') => of(FeedFailureReason.concertMissing),
      ApiException(code: 'AUTH_005') => of(FeedFailureReason.forbidden),
      ApiException(code: 'COMMON_004') => _rejected(error),
      _ => of(FeedFailureReason.failed),
    };
  }

  /// `errors[].field`를 입력칸으로 옮긴다. 아는 칸이 없어도 입력값 문제로 본다.
  static FeedFailure _rejected(FeedErrorDto error) {
    final reasons = <FeedPostField, String>{};
    for (final MapEntry(key: name, value: reason)
        in error.fieldErrors.entries) {
      final field = switch (name.split(RegExp(r'[.\[]')).first) {
        'title' => FeedPostField.title,
        'body' => FeedPostField.body,
        'bandIds' || 'visibility' => FeedPostField.bands,
        'imageFileKeys' => FeedPostField.photos,
        'linkUrls' => FeedPostField.links,
        _ => null,
      };
      if (field == null) continue;
      reasons.update(
        field,
        (previous) => '$previous\n$reason',
        ifAbsent: () => reason,
      );
    }
    return FeedFailure(
      FeedFailureReason.invalid,
      serverReasons: reasons,
      cause: error,
    );
  }

  /// 목록 API가 없는 동안 화면을 확인할 다른 사람 예시 글. 서버에 보내지 않는다.
  List<FeedPost> _samples(int concertId) {
    final now = _clock();
    FeedPost sample({
      required String nickname,
      required String band,
      required bool notice,
      required FeedVisibility visibility,
      required String title,
      required String body,
      required Duration ago,
      int reactions = 0,
    }) => FeedPost(
      feedId: _nextLocalId--,
      concertId: concertId,
      author: FeedAuthor(nickname: nickname),
      isMine: false,
      isNotice: notice,
      visibility: visibility,
      bands: [FeedBand(bandId: 0, name: band)],
      title: title,
      body: body,
      createdAt: now.subtract(ago),
      reactionCount: reactions,
    );
    return [
      sample(
        nickname: '코코',
        band: '오프비트',
        notice: false,
        visibility: FeedVisibility.all,
        title: '셋리스트 공유',
        body: '저희 셋리스트 올립니다. 마지막 곡 순서는 리허설 때 조정 가능합니다.',
        ago: const Duration(minutes: 10),
        reactions: 3,
      ),
      sample(
        nickname: '조하은',
        band: '소음공장',
        notice: true,
        visibility: FeedVisibility.all,
        title: '리허설 순서 확정',
        body: '토요일 리허설은 오후 3시부터 합주실에서 진행해요.',
        ago: const Duration(hours: 5),
        reactions: 5,
      ),
      sample(
        nickname: '콩이',
        band: '소음공장',
        notice: false,
        visibility: FeedVisibility.team,
        title: '합주실 사진',
        body: '합주실 사진 공유해요!',
        ago: const Duration(days: 1),
      ),
    ];
  }
}
