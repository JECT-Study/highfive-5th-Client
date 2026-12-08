import 'feed_post_draft.dart';

/// 피드 목록 위 칩. 서버 `scope`와 1:1. 전체 = 전체 공개 글과 우리 팀 글, 우리 팀 = 내가 속한 밴드들이 쓴 글.
enum FeedScope {
  all('ALL'),
  team('TEAM');

  const FeedScope(this.code);

  final String code;
}

/// 피드 글 정렬 (명세 JECT-203: 최신순·오래된순). 서버 `sort`와 1:1.
enum FeedSort {
  latest('최신순', 'LATEST'),
  oldest('오래된순', 'OLDEST');

  const FeedSort(this.label, this.code);

  final String label;
  final String code;
}

/// 글·댓글을 쓴 사람. 탈퇴한 사람은 서버가 닉네임을 "탈퇴한 사용자"로, 사진을 null로 준다.
class FeedAuthor {
  const FeedAuthor({required this.nickname, this.profileImageUrl});

  final String nickname;
  final String? profileImageUrl;
}

/// 공개 대상 밴드 하나. 카드에 어느 팀 글인지 이름을 보인다.
class FeedBand {
  const FeedBand({required this.bandId, required this.name});

  final int bandId;
  final String name;
}

/// 글에 붙은 사진. 수정은 전체 교체라 남길 사진의 [fileKey]를 다시 보낸다.
class FeedImage {
  const FeedImage({required this.fileKey, required this.url});

  final String fileKey;
  final String url;
}

/// 글에 붙은 파일. 수정은 전체 교체라 남길 파일의 [fileKey]·[fileName]을 다시 보낸다.
class FeedAttachment {
  const FeedAttachment({
    required this.fileKey,
    required this.fileName,
    this.url,
  });

  final String fileKey;
  final String fileName;

  /// 내려받을 주소. 없으면 이름만 보인다.
  final String? url;
}

/// 서버 목록 한 페이지.
class FeedPage<T> {
  const FeedPage({
    required this.items,
    required this.hasNext,
    required this.totalCount,
  });

  final List<T> items;
  final bool hasNext;

  /// 모든 페이지를 합친 수.
  final int totalCount;
}

/// 피드 글 하나.
///
/// 목록(`FeedListItemResponse`)은 본문 앞 100자와 대표 사진 주소만 주고,
/// 상세(`FeedDetailResponse`)는 본문 전체와 사진·파일·링크를 준다. 목록에서 온 글은 [isDetail]이 false다.
class FeedPost {
  const FeedPost({
    required this.feedId,
    required this.concertId,
    required this.author,
    required this.isMine,
    required this.isNotice,
    required this.visibility,
    required this.bands,
    required this.title,
    required this.body,
    required this.createdAt,
    this.isDetail = false,
    this.thumbnailUrl,
    this.images = const [],
    this.attachments = const [],
    this.linkUrls = const [],
    this.reactionCount = 0,
    this.reacted = false,
    this.commentCount = 0,
  });

  final int feedId;
  final int concertId;
  final FeedAuthor author;

  /// 내가 쓴 글. 내 글만 고치고 지울 수 있다.
  final bool isMine;
  final bool isNotice;
  final FeedVisibility visibility;

  /// 공개 대상 밴드. 전체 공개면 서버가 글쓴이의 참여 밴드로 채운다.
  final List<FeedBand> bands;
  final String title;

  /// 목록에서는 본문 앞 100자, 상세에서는 본문 전체.
  final String body;
  final DateTime createdAt;

  /// 상세 응답에서 왔다. 사진·파일·링크가 모두 있어 수정 폼의 처음 값으로 쓸 수 있다.
  final bool isDetail;

  /// 목록 카드에 보일 대표 사진(첫 장). 없으면 null.
  final String? thumbnailUrl;

  /// 상세에서만 채운다. 첫 번째가 대표다.
  final List<FeedImage> images;
  final List<FeedAttachment> attachments;
  final List<String> linkUrls;
  final int reactionCount;

  /// 내가 하트를 눌렀다.
  final bool reacted;

  /// 목록에서만 채운다. 상세는 댓글 목록의 전체 수를 쓴다.
  final int commentCount;

  /// 공지사항 줄에 보일 한 줄. 제목이 없으면 본문 첫 줄이다.
  String get headline {
    final text = title.trim();
    if (text.isNotEmpty) return text;
    return body.trim().split('\n').first;
  }

  /// 수정 폼의 처음 값. 상세([isDetail])에서만 부른다. 목록 글은 본문이 잘려 있다.
  FeedPostDraft toDraft() {
    assert(isDetail, '목록 글은 본문이 잘려 있어 수정 값으로 쓸 수 없다.');
    return FeedPostDraft(
      isNotice: isNotice,
      visibility: visibility,
      bandIds: {for (final band in bands) band.bandId},
      title: title,
      body: body,
      images: images,
      attachments: attachments,
      linkUrls: linkUrls,
    );
  }

  FeedPost copyWith({int? reactionCount, bool? reacted, int? commentCount}) =>
      FeedPost(
        feedId: feedId,
        concertId: concertId,
        author: author,
        isMine: isMine,
        isNotice: isNotice,
        visibility: visibility,
        bands: bands,
        title: title,
        body: body,
        createdAt: createdAt,
        isDetail: isDetail,
        thumbnailUrl: thumbnailUrl,
        images: images,
        attachments: attachments,
        linkUrls: linkUrls,
        reactionCount: reactionCount ?? this.reactionCount,
        reacted: reacted ?? this.reacted,
        commentCount: commentCount ?? this.commentCount,
      );
}
