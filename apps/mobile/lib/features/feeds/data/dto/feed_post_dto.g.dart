// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'feed_post_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FeedBandDto _$FeedBandDtoFromJson(Map<String, dynamic> json) => FeedBandDto(
  bandId: (json['bandId'] as num).toInt(),
  bandName: json['bandName'] as String,
);

FeedImageDto _$FeedImageDtoFromJson(Map<String, dynamic> json) => FeedImageDto(
  fileKey: json['fileKey'] as String,
  url: json['url'] as String,
);

FeedAttachmentDto _$FeedAttachmentDtoFromJson(Map<String, dynamic> json) =>
    FeedAttachmentDto(
      fileKey: json['fileKey'] as String,
      fileName: json['fileName'] as String,
      url: json['url'] as String?,
    );

FeedListItemDto _$FeedListItemDtoFromJson(Map<String, dynamic> json) =>
    FeedListItemDto(
      feedId: (json['feedId'] as num).toInt(),
      isNotice: json['isNotice'] as bool? ?? false,
      visibility: json['visibility'] as String,
      title: json['title'] as String?,
      bodyPreview: json['bodyPreview'] as String?,
      thumbnailUrl: json['thumbnailUrl'] as String?,
      author: FeedAuthorDto.fromJson(json['author'] as Map<String, dynamic>),
      bands:
          (json['bands'] as List<dynamic>?)
              ?.map((e) => FeedBandDto.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      commentCount: (json['commentCount'] as num?)?.toInt() ?? 0,
      reactionCount: (json['reactionCount'] as num?)?.toInt() ?? 0,
      isReacted: json['isReacted'] as bool? ?? false,
      isMine: json['isMine'] as bool? ?? false,
      createdAt: json['createdAt'] as String,
    );

FeedNoticeItemDto _$FeedNoticeItemDtoFromJson(Map<String, dynamic> json) =>
    FeedNoticeItemDto(
      feedId: (json['feedId'] as num).toInt(),
      visibility: json['visibility'] as String,
      title: json['title'] as String?,
      author: FeedAuthorDto.fromJson(json['author'] as Map<String, dynamic>),
      bands:
          (json['bands'] as List<dynamic>?)
              ?.map((e) => FeedBandDto.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      createdAt: json['createdAt'] as String,
    );

FeedDetailDto _$FeedDetailDtoFromJson(
  Map<String, dynamic> json,
) => FeedDetailDto(
  feedId: (json['feedId'] as num).toInt(),
  isNotice: json['isNotice'] as bool? ?? false,
  visibility: json['visibility'] as String,
  title: json['title'] as String?,
  body: json['body'] as String?,
  images:
      (json['images'] as List<dynamic>?)
          ?.map((e) => FeedImageDto.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  attachments:
      (json['attachments'] as List<dynamic>?)
          ?.map((e) => FeedAttachmentDto.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  linkUrls:
      (json['linkUrls'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const [],
  author: FeedAuthorDto.fromJson(json['author'] as Map<String, dynamic>),
  bands:
      (json['bands'] as List<dynamic>?)
          ?.map((e) => FeedBandDto.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  reactionCount: (json['reactionCount'] as num?)?.toInt() ?? 0,
  isReacted: json['isReacted'] as bool? ?? false,
  isMine: json['isMine'] as bool? ?? false,
  createdAt: json['createdAt'] as String,
);

FeedListPageDto _$FeedListPageDtoFromJson(Map<String, dynamic> json) =>
    FeedListPageDto(
      content: (json['content'] as List<dynamic>)
          .map((e) => FeedListItemDto.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasNext: json['hasNext'] as bool,
      totalElements: (json['totalElements'] as num?)?.toInt() ?? 0,
    );

FeedNoticePageDto _$FeedNoticePageDtoFromJson(Map<String, dynamic> json) =>
    FeedNoticePageDto(
      content: (json['content'] as List<dynamic>)
          .map((e) => FeedNoticeItemDto.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasNext: json['hasNext'] as bool,
      totalElements: (json['totalElements'] as num?)?.toInt() ?? 0,
    );
