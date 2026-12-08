import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/feed_repository.dart';
import '../../models/feed_comment.dart';
import '../../models/feed_failure.dart';
import '../../models/feed_post.dart';
import '../../models/feed_post_draft.dart';
import '../providers/feed_providers.dart';

/// 글 상세에서 실패한 요청.
enum FeedDetailAction { comment, deleteComment, notice, delete }

/// 글 상세에서 실패한 요청과 이유. [message]는 서버가 준 입력값 문구(금지어 등)다.
class FeedDetailFailure {
  const FeedDetailFailure(this.action, this.reason, {this.message});

  final FeedDetailAction action;
  final FeedFailureReason reason;
  final String? message;
}

/// 글 상세(댓글) 상태.
class FeedPostDetailState {
  const FeedPostDetailState({
    this.post,
    this.loadFailure,
    this.comments,
    this.commentCount = 0,
    this.commentsHasNext = false,
    this.loadingMoreComments = false,
    this.commentsFailed = false,
    this.sendingComment = false,
    this.deletingCommentIds = const {},
    this.busy = false,
    this.deleted = false,
    this.failure,
  });

  /// 글. 처음 읽기 전에는 null.
  final FeedPost? post;

  /// 글을 읽지 못한 이유. 지워졌으면 [FeedFailureReason.postMissing].
  final FeedFailureReason? loadFailure;

  /// 읽은 댓글 (오래된 순). 처음 읽기 전에는 null.
  final List<FeedComment>? comments;

  /// 모든 댓글 수 (`댓글 N`).
  final int commentCount;
  final bool commentsHasNext;
  final bool loadingMoreComments;

  /// 댓글을 읽지 못했다. 댓글 자리에 다시 시도가 보인다.
  final bool commentsFailed;

  /// 댓글을 보내는 중. 등록은 다시 눌리지 않는다.
  final bool sendingComment;

  /// 지우는 중인 댓글.
  final Set<int> deletingCommentIds;

  /// 공지 전환·글 삭제 중. 더보기를 다시 열지 않는다.
  final bool busy;

  /// 글을 지웠다. 화면이 닫힌다.
  final bool deleted;

  /// 마지막 요청이 실패한 이유. 화면이 안내한 뒤 [FeedPostDetailViewModel.acknowledge]를 부른다.
  final FeedDetailFailure? failure;

  FeedPostDetailState copyWith({
    FeedPost? post,
    FeedFailureReason? Function()? loadFailure,
    List<FeedComment>? comments,
    int? commentCount,
    bool? commentsHasNext,
    bool? loadingMoreComments,
    bool? commentsFailed,
    bool? sendingComment,
    Set<int>? deletingCommentIds,
    bool? busy,
    bool? deleted,
    FeedDetailFailure? Function()? failure,
  }) => FeedPostDetailState(
    post: post ?? this.post,
    loadFailure: loadFailure == null ? this.loadFailure : loadFailure(),
    comments: comments ?? this.comments,
    commentCount: commentCount ?? this.commentCount,
    commentsHasNext: commentsHasNext ?? this.commentsHasNext,
    loadingMoreComments: loadingMoreComments ?? this.loadingMoreComments,
    commentsFailed: commentsFailed ?? this.commentsFailed,
    sendingComment: sendingComment ?? this.sendingComment,
    deletingCommentIds: deletingCommentIds ?? this.deletingCommentIds,
    busy: busy ?? this.busy,
    deleted: deleted ?? this.deleted,
    failure: failure == null ? this.failure : failure(),
  );
}

/// (공연 ID, 글 ID)별 글 상세. 이 글이 고쳐지면(수정 화면·공지 전환) 다시 읽는다.
/// 화면을 닫거나 로그아웃하면 버리고, 그 뒤에 도착한 응답은 반영하지 않는다.
final feedPostDetailProvider = NotifierProvider.autoDispose
    .family<FeedPostDetailViewModel, FeedPostDetailState, (int, int)>(
      FeedPostDetailViewModel.new,
      dependencies: [feedRepositoryProvider],
    );

class FeedPostDetailViewModel extends Notifier<FeedPostDetailState> {
  FeedPostDetailViewModel(this.ids);

  final (int, int) ids;

  int get concertId => ids.$1;
  int get feedId => ids.$2;

  /// 댓글 처음 페이지 요청 번호. 다시 읽은 뒤 늦게 온 이전 응답이 새 목록을 덮지 않게 한다.
  int _commentsLoadId = 0;
  int _commentsPage = 0;

  /// 글을 지우는 중. 삭제가 알리는 변경으로 지워진 글을 다시 읽지 않는다.
  bool _deleting = false;

  @override
  FeedPostDetailState build() {
    final subscription = ref
        .watch(feedRepositoryProvider)
        .changes
        .listen(_apply);
    ref.onDispose(subscription.cancel);
    Future.microtask(reload);
    return const FeedPostDetailState();
  }

  /// 글과 댓글을 다시 읽는다.
  Future<void> reload() => Future.wait([_loadPost(), _loadComments()]);

  Future<void> _loadPost() async {
    try {
      final post = await ref
          .read(feedRepositoryProvider)
          .fetchPost(concertId, feedId);
      if (!ref.mounted || state.deleted) return;
      state = state.copyWith(post: post, loadFailure: () => null);
    } catch (error) {
      if (!ref.mounted || state.deleted) return;
      if (kDebugMode) debugPrint('[FeedPostDetail] 글 읽기 실패: $error');
      state = state.copyWith(
        loadFailure: () =>
            error is FeedFailure ? error.reason : FeedFailureReason.failed,
      );
    }
  }

  Future<void> _loadComments() async {
    final loadId = ++_commentsLoadId;
    try {
      final page = await ref
          .read(feedRepositoryProvider)
          .fetchComments(feedId, page: 1);
      if (!ref.mounted || loadId != _commentsLoadId) return;
      _commentsPage = 1;
      state = state.copyWith(
        comments: page.items,
        commentCount: page.totalCount,
        commentsHasNext: page.hasNext,
        commentsFailed: false,
        loadingMoreComments: false,
      );
    } catch (error) {
      if (!ref.mounted || loadId != _commentsLoadId) return;
      if (kDebugMode) debugPrint('[FeedPostDetail] 댓글 읽기 실패: $error');
      state = state.copyWith(commentsFailed: true, loadingMoreComments: false);
    }
  }

  /// 댓글 목록 끝에 닿았다. 읽는 중이거나 더 없으면 무시한다.
  Future<void> loadMoreComments() async {
    final current = state;
    if (current.comments == null ||
        !current.commentsHasNext ||
        current.loadingMoreComments ||
        current.commentsFailed) {
      return;
    }
    final loadId = _commentsLoadId;
    state = current.copyWith(loadingMoreComments: true);
    try {
      final page = await ref
          .read(feedRepositoryProvider)
          .fetchComments(feedId, page: _commentsPage + 1);
      if (!ref.mounted || loadId != _commentsLoadId) return;
      _commentsPage++;
      final known = {for (final comment in state.comments!) comment.commentId};
      state = state.copyWith(
        comments: [
          ...state.comments!,
          for (final comment in page.items)
            if (!known.contains(comment.commentId)) comment,
        ],
        commentCount: page.totalCount,
        commentsHasNext: page.hasNext,
        loadingMoreComments: false,
      );
    } catch (error) {
      if (!ref.mounted || loadId != _commentsLoadId) return;
      if (kDebugMode) debugPrint('[FeedPostDetail] 댓글 다음 페이지 실패: $error');
      state = state.copyWith(loadingMoreComments: false, commentsFailed: true);
    }
  }

  /// 댓글 읽기 실패 뒤 다시 시도. 처음부터 읽는다.
  Future<void> retryComments() {
    state = state.copyWith(commentsFailed: false);
    return _loadComments();
  }

  /// 댓글을 단다. 올라갔으면 true를 돌려주고 화면이 입력칸을 비운다.
  /// 빈 값이면 보내지 않고, 최대 글자 수를 넘으면 보내지 않고 알린다. 보내는 중에는 다시 보내지 않는다.
  Future<bool> addComment(String body) async {
    final post = state.post;
    final text = body.trim();
    if (post == null || state.sendingComment || text.isEmpty) return false;
    if (text.length > FeedComment.bodyMaxLength) {
      state = state.copyWith(
        failure: () => const FeedDetailFailure(
          FeedDetailAction.comment,
          FeedFailureReason.invalid,
          message: '댓글은 ${FeedComment.bodyMaxLength}자까지 쓸 수 있어요.',
        ),
      );
      return false;
    }
    final operation = ref;
    state = state.copyWith(sendingComment: true);
    try {
      await ref.read(feedRepositoryProvider).createComment(post, text);
      if (!operation.mounted) return true;
      state = state.copyWith(sendingComment: false);
      // 새 댓글은 맨 뒤(오래된 순)다. 처음부터 다시 읽어 서버 순서·수를 맞춘 뒤 돌려준다.
      await _loadComments();
      return true;
    } catch (error) {
      if (!operation.mounted) return false;
      if (kDebugMode) debugPrint('[FeedPostDetail] 댓글 달기 실패: $error');
      state = state.copyWith(
        sendingComment: false,
        failure: () => _failureOf(FeedDetailAction.comment, error),
      );
      _dropIfMissing(error);
      return false;
    }
  }

  /// 내 댓글을 지운다. 화면이 먼저 확인을 받는다.
  Future<void> deleteComment(FeedComment comment) async {
    final post = state.post;
    if (post == null || state.deletingCommentIds.contains(comment.commentId)) {
      return;
    }
    final operation = ref;
    state = state.copyWith(
      deletingCommentIds: {...state.deletingCommentIds, comment.commentId},
    );
    try {
      await ref
          .read(feedRepositoryProvider)
          .deleteComment(post, comment.commentId);
      if (!operation.mounted) return;
      _removeComment(comment.commentId);
    } catch (error) {
      if (!operation.mounted) return;
      if (kDebugMode) debugPrint('[FeedPostDetail] 댓글 삭제 실패: $error');
      state = state.copyWith(
        deletingCommentIds: {...state.deletingCommentIds}
          ..remove(comment.commentId),
        failure: () => _failureOf(FeedDetailAction.deleteComment, error),
      );
      // 이미 지워진 댓글은 목록에서도 뺀다.
      if (error is FeedFailure &&
          error.reason == FeedFailureReason.commentMissing) {
        _removeComment(comment.commentId);
      }
      _dropIfMissing(error);
    }
  }

  /// 내 글을 공지로 올리거나 내린다. 공연 대표자만 부른다 (서버가 최종 판단).
  /// 성공하면 저장소 변경을 듣고 글을 다시 읽는다.
  Future<void> setNotice({required bool notice}) => _run(
    FeedDetailAction.notice,
    (post) => ref.read(feedRepositoryProvider).setNotice(post, notice: notice),
  );

  /// 내 글을 지운다. 화면이 먼저 확인을 받고, 지우면 닫힌다.
  Future<void> delete() => _run(FeedDetailAction.delete, (post) async {
    _deleting = true;
    try {
      await ref.read(feedRepositoryProvider).delete(post);
    } finally {
      _deleting = false;
    }
    if (ref.mounted) state = state.copyWith(deleted: true);
  });

  /// 실패 안내를 닫았다.
  void acknowledge() {
    if (state.failure == null) return;
    state = state.copyWith(failure: () => null);
  }

  Future<void> _run(
    FeedDetailAction action,
    Future<void> Function(FeedPost post) send,
  ) async {
    final post = state.post;
    if (post == null || state.busy) return;
    final operation = ref;
    state = state.copyWith(busy: true);
    try {
      await send(post);
      if (operation.mounted) state = state.copyWith(busy: false);
    } catch (error) {
      if (!operation.mounted) return;
      if (kDebugMode) debugPrint('[FeedPostDetail] 요청 실패: $error');
      state = state.copyWith(
        busy: false,
        failure: () => _failureOf(action, error),
      );
      _dropIfMissing(error);
    }
  }

  /// 다른 화면(수정)이나 이 화면의 공지 전환으로 이 글이 바뀌면 다시 읽는다.
  /// 댓글 수 변경은 이 화면이 보낸 것이라 이미 맞춰 두었다.
  void _apply(FeedChange change) {
    if (!ref.mounted || state.deleted || _deleting) return;
    if (change case FeedPostsChanged(feedId: final id?) when id == feedId) {
      _loadPost();
    }
  }

  /// 글이 지워졌으면 글 자리에 "삭제된 글" 안내를 보인다.
  void _dropIfMissing(Object error) {
    if (error is FeedFailure && error.reason == FeedFailureReason.postMissing) {
      state = state.copyWith(loadFailure: () => FeedFailureReason.postMissing);
    }
  }

  void _removeComment(int commentId) {
    final comments = state.comments ?? const <FeedComment>[];
    final removed = comments.any((comment) => comment.commentId == commentId);
    state = state.copyWith(
      comments: [
        for (final comment in comments)
          if (comment.commentId != commentId) comment,
      ],
      commentCount: removed && state.commentCount > 0
          ? state.commentCount - 1
          : state.commentCount,
      deletingCommentIds: {...state.deletingCommentIds}..remove(commentId),
    );
  }

  static FeedDetailFailure _failureOf(FeedDetailAction action, Object error) {
    if (error is! FeedFailure) {
      return FeedDetailFailure(action, FeedFailureReason.failed);
    }
    return FeedDetailFailure(
      action,
      error.reason,
      message: error.serverReasons[FeedPostField.body],
    );
  }
}
