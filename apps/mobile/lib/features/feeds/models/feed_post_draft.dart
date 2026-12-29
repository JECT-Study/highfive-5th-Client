import 'feed_post.dart';

/// 피드 글의 공개 대상. 서버 `visibility` 값과 1:1.
enum FeedVisibility {
  /// 전체 참여 팀
  all('ALL'),

  /// 우리 팀만 (고른 내 밴드만)
  team('TEAM');

  const FeedVisibility(this.code);

  final String code;
}

/// 글쓰기 폼에서 고칠 수 있는 항목. 순서는 화면 위에서 아래 순서다.
enum FeedPostField { bands, title, body, photos, files, links }

/// 항목을 고쳐야 하는 이유. 안내 문구는 화면이 정한다.
enum FeedPostIssue {
  /// 비었다 (제목, 본문, 우리 팀만인데 고른 팀 없음).
  missing,

  /// 글자 수나 개수가 서버 최대를 넘는다.
  tooLong,

  /// 서버가 받지 않았다 (`COMMON_004`). 문구는 서버 `reason`을 보인다.
  rejected,
}

/// 피드 글쓰기·수정 폼의 입력값. Swagger `FeedWriteRequest` 검증과 같은 규칙으로 [validate]한다.
/// 최종 판단은 서버가 한다.
///
/// 사진은 업로드가 끝난 것만 담는다. 새로 고른 사진은 폼 상태가 들고 있다가 보낼 때 올려서 붙인다.
/// 파일은 아직 새로 붙일 수 없고, 수정할 때 이미 있는 파일만 남기거나 뺀다.
class FeedPostDraft {
  const FeedPostDraft({
    this.isNotice = false,
    this.visibility = FeedVisibility.all,
    this.bandIds = const {},
    this.title = '',
    this.body = '',
    this.images = const [],
    this.attachments = const [],
    this.linkUrls = const [],
  });

  static const titleMaxLength = 100;
  static const bodyMaxLength = 2000;
  static const photoMaxCount = 10;
  static const photoMaxBytes = 10 * 1024 * 1024;
  static const linkMaxCount = 3; // QA Figma 3479:118416: 링크는 3개까지

  /// 공지로 올리기. 공연 대표자만 켤 수 있다 (화면이 스위치를 숨긴다).
  final bool isNotice;
  final FeedVisibility visibility;

  /// [FeedVisibility.team]일 때 공개할 내 밴드. 두 팀에 속하면 둘 다 고를 수 있다.
  final Set<int> bandIds;
  final String title;
  final String body;

  /// 글에 남길 사진. 첫 번째가 대표(목록 썸네일)다.
  final List<FeedImage> images;

  /// 글에 남길 파일.
  final List<FeedAttachment> attachments;
  final List<String> linkUrls;

  FeedPostDraft copyWith({
    bool? isNotice,
    FeedVisibility? visibility,
    Set<int>? bandIds,
    String? title,
    String? body,
    List<FeedImage>? images,
    List<FeedAttachment>? attachments,
    List<String>? linkUrls,
  }) => FeedPostDraft(
    isNotice: isNotice ?? this.isNotice,
    visibility: visibility ?? this.visibility,
    bandIds: bandIds ?? this.bandIds,
    title: title ?? this.title,
    body: body ?? this.body,
    images: images ?? this.images,
    attachments: attachments ?? this.attachments,
    linkUrls: linkUrls ?? this.linkUrls,
  );

  /// 고쳐야 할 항목. 비어 있으면 보낼 수 있다.
  Map<FeedPostField, FeedPostIssue> validate() {
    final issues = <FeedPostField, FeedPostIssue>{};
    if (visibility == FeedVisibility.team && bandIds.isEmpty) {
      issues[FeedPostField.bands] = FeedPostIssue.missing;
    }
    final titleText = title.trim();
    if (titleText.isEmpty) {
      issues[FeedPostField.title] = FeedPostIssue.missing;
    } else if (titleText.length > titleMaxLength) {
      issues[FeedPostField.title] = FeedPostIssue.tooLong;
    }
    final bodyText = body.trim();
    if (bodyText.isEmpty) {
      issues[FeedPostField.body] = FeedPostIssue.missing;
    } else if (bodyText.length > bodyMaxLength) {
      issues[FeedPostField.body] = FeedPostIssue.tooLong;
    }
    if (images.length > photoMaxCount) {
      issues[FeedPostField.photos] = FeedPostIssue.tooLong;
    }
    // 빈 줄은 보내지 않으니 세지 않는다.
    if (linkUrls.where((url) => url.trim().isNotEmpty).length > linkMaxCount) {
      issues[FeedPostField.links] = FeedPostIssue.tooLong;
    }
    return issues;
  }
}
