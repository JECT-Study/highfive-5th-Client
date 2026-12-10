/// 채팅방 신고 사유. 하나만 고른다. [etc]는 내용을 함께 보낸다 (docs/api/chat.md).
enum ChatReportReason {
  spamAd,
  abuseHarassment,
  obsceneViolent,
  impersonation,
  etc;

  /// 기타 사유 내용의 최대 글자 수 (서버 제한).
  static const detailMaxLength = 100;
}
