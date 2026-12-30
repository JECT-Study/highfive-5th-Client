import 'package:json_annotation/json_annotation.dart';

import '../../models/feed_post_draft.dart';

part 'feed_write_request_dto.g.dart';

/// `POST /api/v1/concerts/{concertId}/feeds`·`PUT /api/v1/feeds/{feedId}` 요청 본문
/// (Swagger `FeedWriteRequest`). 수정은 전체 교체라 작성과 같은 본문을 보낸다.
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  explicitToJson: true,
)
class FeedWriteRequestDto {
  const FeedWriteRequestDto({
    required this.isNotice,
    required this.visibility,
    required this.title,
    required this.body,
    this.bandIds,
    this.imageFileKeys = const [],
    this.attachments = const [],
    this.linkUrls = const [],
  });

  /// [FeedPostDraft.validate]를 통과한 값에서만 만든다. 제목·본문·링크는 앞뒤 공백을 뺀다.
  ///
  /// 수정은 전체 교체라 남길 사진·파일의 fileKey도 다시 보낸다.
  /// 전체 공개면 서버가 내 참여 밴드로 채우므로 [bandIds]를 보내지 않는다.
  factory FeedWriteRequestDto.fromDraft(FeedPostDraft draft) =>
      FeedWriteRequestDto(
        isNotice: draft.isNotice,
        visibility: draft.visibility.code,
        bandIds: draft.visibility == FeedVisibility.team
            ? (draft.bandIds.toList()..sort())
            : null,
        title: draft.title.trim(),
        body: draft.body.trim(),
        imageFileKeys: [for (final image in draft.images) image.fileKey],
        attachments: [
          for (final file in draft.attachments)
            FeedAttachmentRequestDto(
              fileKey: file.fileKey,
              fileName: file.fileName,
            ),
        ],
        // 링크 칸은 빈 줄로 추가되므로 비어 있는 줄은 빼고 보낸다.
        linkUrls: [
          for (final url in draft.linkUrls)
            if (url.trim().isNotEmpty) url.trim(),
        ],
      );

  final bool isNotice;

  /// `ALL` / `TEAM`.
  final String visibility;
  final List<int>? bandIds;
  final String title;
  final String body;
  final List<String> imageFileKeys;
  final List<FeedAttachmentRequestDto> attachments;
  final List<String> linkUrls;

  Map<String, dynamic> toJson() => _$FeedWriteRequestDtoToJson(this);
}

/// 요청의 첨부 파일 하나 (`attachments[]`).
@JsonSerializable(createFactory: false)
class FeedAttachmentRequestDto {
  const FeedAttachmentRequestDto({
    required this.fileKey,
    required this.fileName,
  });

  final String fileKey;
  final String fileName;

  Map<String, dynamic> toJson() => _$FeedAttachmentRequestDtoToJson(this);
}
