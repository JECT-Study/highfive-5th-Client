import 'package:json_annotation/json_annotation.dart';

import '../../models/feed_comment.dart';
import '../../models/feed_post.dart';

part 'feed_comment_dto.g.dart';

/// 댓글 목록 응답의 `data` (`PageResponseFeedCommentResponse`) 중 앱이 쓰는 필드.
@JsonSerializable(createToJson: false)
class FeedCommentPageDto {
  const FeedCommentPageDto({
    required this.content,
    required this.page,
    required this.hasNext,
  });

  factory FeedCommentPageDto.fromJson(Map<String, dynamic> json) =>
      _$FeedCommentPageDtoFromJson(json);

  final List<FeedCommentDto> content;
  final int page;
  final bool hasNext;

  FeedCommentPage toModel() => FeedCommentPage(
    comments: [for (final comment in content) comment.toModel()],
    page: page,
    hasNext: hasNext,
  );
}

/// 댓글 하나 (`FeedCommentResponse`).
@JsonSerializable(createToJson: false)
class FeedCommentDto {
  const FeedCommentDto({
    required this.commentId,
    required this.body,
    required this.author,
    this.isMine = false,
    required this.createdAt,
  });

  factory FeedCommentDto.fromJson(Map<String, dynamic> json) =>
      _$FeedCommentDtoFromJson(json);

  final int commentId;
  final String body;
  final FeedAuthorDto author;
  final bool isMine;

  /// 서버 시각 (ISO-8601).
  final String createdAt;

  FeedComment toModel() => FeedComment(
    commentId: commentId,
    body: body,
    author: author.toModel(),
    isMine: isMine,
    createdAt: DateTime.parse(createdAt),
  );
}

/// 글쓴이 (`Author`·`MyInfoResponse`의 닉네임·사진).
@JsonSerializable(createToJson: false)
class FeedAuthorDto {
  const FeedAuthorDto({required this.nickname, this.profileImageUrl});

  factory FeedAuthorDto.fromJson(Map<String, dynamic> json) =>
      _$FeedAuthorDtoFromJson(json);

  final String nickname;
  final String? profileImageUrl;

  FeedAuthor toModel() => FeedAuthor(
    nickname: nickname,
    profileImageUrl: profileImageUrl?.isEmpty ?? true ? null : profileImageUrl,
  );
}
