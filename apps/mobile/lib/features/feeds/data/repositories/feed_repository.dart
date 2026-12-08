import 'dart:async';

import '../../../../core/error/app_exception.dart';
import '../../models/feed_comment.dart';
import '../../models/feed_failure.dart';
import '../../models/feed_post.dart';
import '../../models/feed_post_draft.dart';
import '../dto/feed_error_dto.dart';
import '../dto/feed_write_request_dto.dart';
import '../services/feed_service.dart';

/// 저장소가 알리는 변경. 열린 피드 탭·공지 목록·글 상세가 듣고 맞춘다.
sealed class FeedChange {
  const FeedChange(this.concertId);

  final int concertId;
}

/// 글을 쓰거나 고치거나 지웠다. 목록은 처음부터 다시 읽고, 그 글의 상세도 다시 읽는다.
/// [feedId]가 null이면 새 글이다.
final class FeedPostsChanged extends FeedChange {
  const FeedPostsChanged(super.concertId, {this.feedId});

  final int? feedId;
}

/// 글의 댓글 수가 [delta]만큼 바뀌었다. 목록은 그 카드의 댓글 수만 고친다.
final class FeedCommentsChanged extends FeedChange {
  const FeedCommentsChanged(super.concertId, this.feedId, this.delta);

  final int feedId;
  final int delta;
}

/// 공연 피드 읽기·쓰기 계약. 실패는 [FeedFailure]로 던진다.
abstract interface class FeedRepository {
  /// 쓰기가 끝날 때마다 알린다.
  Stream<FeedChange> get changes;

  /// 공지를 뺀 글 한 페이지. [page]는 1부터.
  Future<FeedPage<FeedPost>> fetchFeed(
    int concertId, {
    required FeedScope scope,
    required FeedSort sort,
    required int page,
  });

  /// 공지 한 페이지 (최신순). 피드 탭 위는 [size] 2로 읽고 [FeedPage.hasNext]로 더보기를 정한다.
  Future<FeedPage<FeedPost>> fetchNotices(
    int concertId, {
    required FeedScope scope,
    required int page,
    required int size,
  });

  /// 글 한 건 (본문 전체, 사진·파일·링크). 없으면 [FeedFailureReason.postMissing].
  Future<FeedPost> fetchPost(int concertId, int feedId);

  /// [draft]로 글을 쓰고 새 글 ID를 돌려준다.
  Future<int> create(int concertId, FeedPostDraft draft);

  /// 내 글을 [draft]로 통째로 바꾼다.
  Future<void> update(FeedPost post, FeedPostDraft draft);

  /// 내 글을 공지로 올리거나 내린다. 수정이 전체 교체라 목록 글이면 상세를 먼저 읽어 나머지 값을 그대로 보낸다.
  Future<void> setNotice(FeedPost post, {required bool notice});

  /// 내 글을 지운다. 댓글·하트도 함께 지워진다.
  Future<void> delete(FeedPost post);

  /// 하트를 누르거나 취소하고, 서버가 센 하트 수를 돌려준다.
  Future<int> setReaction(FeedPost post, {required bool reacted});

  /// 댓글 한 페이지 (오래된 순). [page]는 1부터.
  Future<FeedPage<FeedComment>> fetchComments(int feedId, {required int page});

  /// 댓글을 달고 새 댓글 ID를 돌려준다.
  Future<int> createComment(FeedPost post, String body);

  /// 내 댓글을 지운다. 고치기는 없다.
  Future<void> deleteComment(FeedPost post, int commentId);
}

/// 공연 피드 API (docs/api/concert-feed.md). 서버 오류는 [FeedFailure]로 바꿔 던진다.
///
/// 캐시는 두지 않는다. 쓰기가 끝나면 [changes]로 알려 열린 목록·상세가 맞춘다.
class RemoteFeedRepository implements FeedRepository {
  RemoteFeedRepository(this._service);

  static const feedPageSize = 20;

  /// 서버 최대. 댓글은 대부분 한 번에 읽는다.
  static const commentPageSize = 100;

  final FeedService _service;
  final _changes = StreamController<FeedChange>.broadcast();

  @override
  Stream<FeedChange> get changes => _changes.stream;

  @override
  Future<FeedPage<FeedPost>> fetchFeed(
    int concertId, {
    required FeedScope scope,
    required FeedSort sort,
    required int page,
  }) => _call(
    () async => (await _service.fetchFeeds(
      concertId,
      scope: scope.code,
      sort: sort.code,
      page: page,
      size: feedPageSize,
    )).toModel(concertId),
  );

  @override
  Future<FeedPage<FeedPost>> fetchNotices(
    int concertId, {
    required FeedScope scope,
    required int page,
    required int size,
  }) => _call(
    () async => (await _service.fetchNotices(
      concertId,
      scope: scope.code,
      page: page,
      size: size,
    )).toModel(concertId),
  );

  @override
  Future<FeedPost> fetchPost(int concertId, int feedId) => _call(
    () async => (await _service.fetchDetail(feedId)).toModel(concertId),
  );

  @override
  Future<int> create(int concertId, FeedPostDraft draft) => _call(() async {
    final feedId = await _service.create(
      concertId,
      FeedWriteRequestDto.fromDraft(draft),
    );
    _emit(FeedPostsChanged(concertId));
    return feedId;
  });

  @override
  Future<void> update(FeedPost post, FeedPostDraft draft) => _call(() async {
    await _service.update(post.feedId, FeedWriteRequestDto.fromDraft(draft));
    _emit(FeedPostsChanged(post.concertId, feedId: post.feedId));
  });

  @override
  Future<void> setNotice(FeedPost post, {required bool notice}) async {
    final detail = post.isDetail
        ? post
        : await fetchPost(post.concertId, post.feedId);
    await update(detail, detail.toDraft().copyWith(isNotice: notice));
  }

  @override
  Future<void> delete(FeedPost post) => _call(() async {
    await _service.delete(post.feedId);
    _emit(FeedPostsChanged(post.concertId, feedId: post.feedId));
  });

  @override
  Future<int> setReaction(FeedPost post, {required bool reacted}) =>
      _call(() => _service.setReaction(post.feedId, reacted: reacted));

  @override
  Future<FeedPage<FeedComment>> fetchComments(
    int feedId, {
    required int page,
  }) => _call(
    () async => (await _service.fetchComments(
      feedId,
      page: page,
      size: commentPageSize,
    )).toModel(),
  );

  @override
  Future<int> createComment(FeedPost post, String body) => _call(() async {
    final commentId = await _service.createComment(post.feedId, body.trim());
    _emit(FeedCommentsChanged(post.concertId, post.feedId, 1));
    return commentId;
  });

  @override
  Future<void> deleteComment(FeedPost post, int commentId) => _call(() async {
    await _service.deleteComment(post.feedId, commentId);
    _emit(FeedCommentsChanged(post.concertId, post.feedId, -1));
  });

  void _emit(FeedChange change) {
    if (!_changes.isClosed) _changes.add(change);
  }

  Future<T> _call<T>(Future<T> Function() send) async {
    try {
      return await send();
    } on FeedErrorDto catch (error) {
      throw failureOf(error);
    }
  }

  /// 서버 오류 코드 → 실패 이유 (docs/api/concert-feed.md "에러").
  static FeedFailure failureOf(FeedErrorDto error) {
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
  /// 금지어도 서버가 이 코드로 막으면 그 칸 아래에 서버 문구가 보인다.
  static FeedFailure _rejected(FeedErrorDto error) {
    final reasons = <FeedPostField, String>{};
    for (final MapEntry(key: name, value: reason)
        in error.fieldErrors.entries) {
      final field = switch (name.split(RegExp(r'[.\[]')).first) {
        'title' => FeedPostField.title,
        'body' => FeedPostField.body,
        'bandIds' || 'visibility' => FeedPostField.bands,
        'imageFileKeys' => FeedPostField.photos,
        'attachments' => FeedPostField.files,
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
}
