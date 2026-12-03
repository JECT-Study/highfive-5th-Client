import 'package:json_annotation/json_annotation.dart';

import '../../models/feed_post_draft.dart';

part 'feed_write_request_dto.g.dart';

/// `POST /api/v1/concerts/{concertId}/feeds`·`PUT /api/v1/feeds/{feedId}` 요청 본문
/// (Swagger `FeedWriteRequest`). 수정은 전체 교체라 작성과 같은 본문을 보낸다.
@JsonSerializable(createFactory: false, includeIfNull: false)
class FeedWriteRequestDto {
  const FeedWriteRequestDto({
    required this.isNotice,
    required this.visibility,
    required this.title,
    required this.body,
    this.bandIds,
    this.imageFileKeys = const [],
    this.linkUrls = const [],
  });

  /// [FeedPostDraft.validate]를 통과한 값에서만 만든다. 제목·본문·링크는 앞뒤 공백을 뺀다.
  ///
  /// 사진·첨부 파일은 업로드 API가 아직 가짜라 보내지 않는다 (docs/api/concert-feed.md).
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
        linkUrls: [for (final url in draft.linkUrls) url.trim()],
      );

  final bool isNotice;

  /// `ALL` / `TEAM`.
  final String visibility;
  final List<int>? bandIds;
  final String title;
  final String body;
  final List<String> imageFileKeys;
  final List<String> linkUrls;

  Map<String, dynamic> toJson() => _$FeedWriteRequestDtoToJson(this);
}
