import 'feed_post_draft.dart';

/// 피드 글·댓글·하트 요청이 실패한 이유. 오류 코드와 앱 처리는 docs/api/concert-feed.md "에러".
enum FeedFailureReason {
  /// 입력값을 서버가 받지 않았다 (`COMMON_004`). [FeedFailure.serverReasons]에 입력칸별 문구가 있다.
  invalid,

  /// 글이 없거나 이미 지워졌다 (`CONCERT_004`).
  postMissing,

  /// 댓글이 없거나 이미 지워졌다 (`CONCERT_005`).
  commentMissing,

  /// 공연이 없거나 삭제됐다 (`CONCERT_001`).
  concertMissing,

  /// 참여 팀 멤버가 아니거나, 작성자가 아니거나, 공개 대상이 아니다 (`AUTH_005`).
  forbidden,

  /// 사진을 올리지 못해 글을 보내지 않았다. 다시 누르면 남은 사진부터 올린다.
  photoUploadFailed,

  /// 서버가 사진의 형식·용량을 받지 않아 글을 보내지 않았다.
  photoRejected,

  /// 보내지 못했거나 응답을 받지 못했다. 입력값을 그대로 두고 다시 누를 수 있다.
  failed,
}

/// 피드 요청 실패.
class FeedFailure implements Exception {
  const FeedFailure(this.reason, {this.serverReasons = const {}, this.cause});

  final FeedFailureReason reason;

  /// `COMMON_004`의 `errors[].reason`. 입력칸 아래에 서버 문구를 그대로 보인다.
  final Map<FeedPostField, String> serverReasons;

  /// 원래 오류. 디버그 로그에서 서버 오류 코드를 보려고 둔다.
  final Object? cause;

  @override
  String toString() => 'FeedFailure(${reason.name}, $serverReasons, $cause)';
}
