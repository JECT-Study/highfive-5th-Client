// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'feed_comment_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FeedCommentPageDto _$FeedCommentPageDtoFromJson(Map<String, dynamic> json) =>
    FeedCommentPageDto(
      content: (json['content'] as List<dynamic>)
          .map((e) => FeedCommentDto.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasNext: json['hasNext'] as bool,
      totalElements: (json['totalElements'] as num?)?.toInt() ?? 0,
    );

FeedCommentDto _$FeedCommentDtoFromJson(Map<String, dynamic> json) =>
    FeedCommentDto(
      commentId: (json['commentId'] as num).toInt(),
      body: json['body'] as String,
      author: FeedAuthorDto.fromJson(json['author'] as Map<String, dynamic>),
      isMine: json['isMine'] as bool? ?? false,
      createdAt: json['createdAt'] as String,
    );

FeedAuthorDto _$FeedAuthorDtoFromJson(Map<String, dynamic> json) =>
    FeedAuthorDto(
      nickname: json['nickname'] as String,
      profileImageUrl: json['profileImageUrl'] as String?,
    );
