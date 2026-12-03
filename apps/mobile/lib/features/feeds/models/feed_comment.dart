import 'feed_post.dart';

/// 글에 단 댓글. 지울 수만 있고 고칠 수 없다.
class FeedComment {
  const FeedComment({
    required this.commentId,
    required this.body,
    required this.author,
    required this.isMine,
    required this.createdAt,
  });

  static const bodyMaxLength = 1000;

  final int commentId;
  final String body;
  final FeedAuthor author;

  /// 내가 단 댓글. 내 댓글만 지울 수 있다.
  final bool isMine;
  final DateTime createdAt;
}

/// 댓글 한 페이지 (오래된 순).
class FeedCommentPage {
  const FeedCommentPage({
    required this.comments,
    required this.page,
    required this.hasNext,
  });

  final List<FeedComment> comments;

  /// 1부터.
  final int page;
  final bool hasNext;
}
