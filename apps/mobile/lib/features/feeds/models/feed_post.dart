import 'feed_post_draft.dart';

/// 피드 목록 위 칩. 전체 = 모든 글, 우리 팀 = 내 밴드에만 공개한 글.
enum FeedScope { all, team }

/// 피드 글 정렬 (명세 JECT-203: 최신순·오래된순). 쓴 시각 기준.
enum FeedSort {
  latest('최신순'),
  oldest('오래된순');

  const FeedSort(this.label);

  final String label;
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

/// 피드 글 하나.
///
/// 목록·상세 조회 API가 아직 없어 이 값은 앱이 쓴 글을 기억해 둔 것이다
/// (docs/api/concert-feed.md). 조회 API가 생기면 그 응답을 이 모양으로 옮긴다.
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
    this.photoPaths = const [],
    this.linkUrls = const [],
    this.fileNames = const [],
    this.reactionCount = 0,
    this.reacted = false,
    this.commentCount = 0,
  });

  /// 서버 글은 양수, 앱 안에서만 있는 예시 글(목업)은 음수다.
  final int feedId;
  final int concertId;
  final FeedAuthor author;

  /// 내가 쓴 글. 내 글만 고치고 지울 수 있다.
  final bool isMine;
  final bool isNotice;
  final FeedVisibility visibility;

  /// 공개 대상 밴드. 전체 공개면 비어 있다.
  final List<FeedBand> bands;
  final String title;
  final String body;
  final DateTime createdAt;

  /// 첫 번째가 대표(목록 썸네일)다.
  final List<String> photoPaths;
  final List<String> linkUrls;
  final List<String> fileNames;
  final int reactionCount;

  /// 내가 하트를 눌렀다.
  final bool reacted;
  final int commentCount;

  /// 공지사항 줄에 보일 한 줄. 제목이 없으면 본문 첫 줄이다.
  String get headline {
    final text = title.trim();
    if (text.isNotEmpty) return text;
    return body.trim().split('\n').first;
  }

  /// 우리 팀 칩에서 보이는 글.
  bool matches(FeedScope scope) =>
      scope == FeedScope.all || visibility == FeedVisibility.team;

  /// 수정 폼의 처음 값.
  FeedPostDraft toDraft() => FeedPostDraft(
    isNotice: isNotice,
    visibility: visibility,
    bandIds: {for (final band in bands) band.bandId},
    title: title,
    body: body,
    photoPaths: photoPaths,
    linkUrls: linkUrls,
    fileNames: fileNames,
  );

  FeedPost copyWith({
    bool? isNotice,
    FeedVisibility? visibility,
    List<FeedBand>? bands,
    String? title,
    String? body,
    List<String>? photoPaths,
    List<String>? linkUrls,
    List<String>? fileNames,
    int? reactionCount,
    bool? reacted,
    int? commentCount,
  }) => FeedPost(
    feedId: feedId,
    concertId: concertId,
    author: author,
    isMine: isMine,
    isNotice: isNotice ?? this.isNotice,
    visibility: visibility ?? this.visibility,
    bands: bands ?? this.bands,
    title: title ?? this.title,
    body: body ?? this.body,
    createdAt: createdAt,
    photoPaths: photoPaths ?? this.photoPaths,
    linkUrls: linkUrls ?? this.linkUrls,
    fileNames: fileNames ?? this.fileNames,
    reactionCount: reactionCount ?? this.reactionCount,
    reacted: reacted ?? this.reacted,
    commentCount: commentCount ?? this.commentCount,
  );
}
