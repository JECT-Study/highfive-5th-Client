import 'package:json_annotation/json_annotation.dart';

import '../../models/feed_post.dart';
import '../../models/feed_post_draft.dart';
import 'feed_comment_dto.dart';

part 'feed_post_dto.g.dart';

/// 서버 시각. 시간대가 없으면 한국 시각으로 본다 (다른 기능의 서버 시각과 같다).
DateTime feedServerTime(String value) {
  final hasOffset = RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(value);
  return DateTime.parse(hasOffset ? value : '$value+09:00').toUtc();
}

FeedVisibility _visibility(String code) => FeedVisibility.values.firstWhere(
  (visibility) => visibility.code == code,
  orElse: () => throw FormatException('모르는 공개 대상: $code'),
);

/// 공개 대상 밴드 (`FeedBandResponse`).
@JsonSerializable(createToJson: false)
class FeedBandDto {
  const FeedBandDto({required this.bandId, required this.bandName});

  factory FeedBandDto.fromJson(Map<String, dynamic> json) =>
      _$FeedBandDtoFromJson(json);

  final int bandId;
  final String bandName;

  FeedBand toModel() => FeedBand(bandId: bandId, name: bandName);
}

/// 글 사진 (`FeedImageResponse`).
@JsonSerializable(createToJson: false)
class FeedImageDto {
  const FeedImageDto({required this.fileKey, required this.url});

  factory FeedImageDto.fromJson(Map<String, dynamic> json) =>
      _$FeedImageDtoFromJson(json);

  final String fileKey;
  final String url;

  FeedImage toModel() => FeedImage(fileKey: fileKey, url: url);
}

/// 글 파일 (`FeedAttachmentResponse`).
@JsonSerializable(createToJson: false)
class FeedAttachmentDto {
  const FeedAttachmentDto({
    required this.fileKey,
    required this.fileName,
    this.url,
  });

  factory FeedAttachmentDto.fromJson(Map<String, dynamic> json) =>
      _$FeedAttachmentDtoFromJson(json);

  final String fileKey;
  final String fileName;
  final String? url;

  FeedAttachment toModel() => FeedAttachment(
    fileKey: fileKey,
    fileName: fileName,
    url: url?.isEmpty ?? true ? null : url,
  );
}

/// 피드 목록의 글 하나 (`FeedListItemResponse`). 본문은 앞 100자다.
@JsonSerializable(createToJson: false)
class FeedListItemDto {
  const FeedListItemDto({
    required this.feedId,
    this.isNotice = false,
    required this.visibility,
    this.title,
    this.bodyPreview,
    this.thumbnailUrl,
    required this.author,
    this.bands = const [],
    this.commentCount = 0,
    this.reactionCount = 0,
    this.isReacted = false,
    this.isMine = false,
    required this.createdAt,
  });

  factory FeedListItemDto.fromJson(Map<String, dynamic> json) =>
      _$FeedListItemDtoFromJson(json);

  final int feedId;
  final bool isNotice;
  final String visibility;
  final String? title;
  final String? bodyPreview;
  final String? thumbnailUrl;
  final FeedAuthorDto author;
  final List<FeedBandDto> bands;
  final int commentCount;
  final int reactionCount;
  final bool isReacted;
  final bool isMine;
  final String createdAt;

  FeedPost toModel(int concertId) => FeedPost(
    feedId: feedId,
    concertId: concertId,
    author: author.toModel(),
    isMine: isMine,
    isNotice: isNotice,
    visibility: _visibility(visibility),
    bands: [for (final band in bands) band.toModel()],
    title: title ?? '',
    body: bodyPreview ?? '',
    createdAt: feedServerTime(createdAt),
    thumbnailUrl: thumbnailUrl?.isEmpty ?? true ? null : thumbnailUrl,
    reactionCount: reactionCount,
    reacted: isReacted,
    commentCount: commentCount,
  );
}

/// 공지 목록의 공지 하나 (`FeedNoticeItemResponse`). 본문은 없다.
@JsonSerializable(createToJson: false)
class FeedNoticeItemDto {
  const FeedNoticeItemDto({
    required this.feedId,
    required this.visibility,
    this.title,
    required this.author,
    this.bands = const [],
    required this.createdAt,
  });

  factory FeedNoticeItemDto.fromJson(Map<String, dynamic> json) =>
      _$FeedNoticeItemDtoFromJson(json);

  final int feedId;
  final String visibility;
  final String? title;
  final FeedAuthorDto author;
  final List<FeedBandDto> bands;
  final String createdAt;

  FeedPost toModel(int concertId) => FeedPost(
    feedId: feedId,
    concertId: concertId,
    author: author.toModel(),
    // 공지 응답에는 작성자 여부가 없다. 공지 줄은 글 상세를 열고, 관리는 상세에서 한다.
    isMine: false,
    isNotice: true,
    visibility: _visibility(visibility),
    bands: [for (final band in bands) band.toModel()],
    title: title ?? '',
    body: '',
    createdAt: feedServerTime(createdAt),
  );
}

/// 글 상세 (`FeedDetailResponse`). 댓글은 따로 읽는다.
@JsonSerializable(createToJson: false)
class FeedDetailDto {
  const FeedDetailDto({
    required this.feedId,
    this.isNotice = false,
    required this.visibility,
    this.title,
    this.body,
    this.images = const [],
    this.attachments = const [],
    this.linkUrls = const [],
    required this.author,
    this.bands = const [],
    this.reactionCount = 0,
    this.isReacted = false,
    this.isMine = false,
    required this.createdAt,
  });

  factory FeedDetailDto.fromJson(Map<String, dynamic> json) =>
      _$FeedDetailDtoFromJson(json);

  final int feedId;
  final bool isNotice;
  final String visibility;
  final String? title;
  final String? body;
  final List<FeedImageDto> images;
  final List<FeedAttachmentDto> attachments;
  final List<String> linkUrls;
  final FeedAuthorDto author;
  final List<FeedBandDto> bands;
  final int reactionCount;
  final bool isReacted;
  final bool isMine;
  final String createdAt;

  FeedPost toModel(int concertId) => FeedPost(
    feedId: feedId,
    concertId: concertId,
    author: author.toModel(),
    isMine: isMine,
    isNotice: isNotice,
    visibility: _visibility(visibility),
    bands: [for (final band in bands) band.toModel()],
    title: title ?? '',
    body: body ?? '',
    createdAt: feedServerTime(createdAt),
    isDetail: true,
    thumbnailUrl: images.firstOrNull?.url,
    images: [for (final image in images) image.toModel()],
    attachments: [for (final file in attachments) file.toModel()],
    linkUrls: linkUrls,
    reactionCount: reactionCount,
    reacted: isReacted,
  );
}

/// 글 목록 한 페이지 (`PageResponseFeedListItemResponse`).
@JsonSerializable(createToJson: false)
class FeedListPageDto {
  const FeedListPageDto({
    required this.content,
    required this.hasNext,
    this.totalElements = 0,
  });

  factory FeedListPageDto.fromJson(Map<String, dynamic> json) =>
      _$FeedListPageDtoFromJson(json);

  final List<FeedListItemDto> content;
  final bool hasNext;
  final int totalElements;

  FeedPage<FeedPost> toModel(int concertId) => FeedPage(
    items: [for (final item in content) item.toModel(concertId)],
    hasNext: hasNext,
    totalCount: totalElements,
  );
}

/// 공지 목록 한 페이지 (`PageResponseFeedNoticeItemResponse`).
@JsonSerializable(createToJson: false)
class FeedNoticePageDto {
  const FeedNoticePageDto({
    required this.content,
    required this.hasNext,
    this.totalElements = 0,
  });

  factory FeedNoticePageDto.fromJson(Map<String, dynamic> json) =>
      _$FeedNoticePageDtoFromJson(json);

  final List<FeedNoticeItemDto> content;
  final bool hasNext;
  final int totalElements;

  FeedPage<FeedPost> toModel(int concertId) => FeedPage(
    items: [for (final item in content) item.toModel(concertId)],
    hasNext: hasNext,
    totalCount: totalElements,
  );
}
