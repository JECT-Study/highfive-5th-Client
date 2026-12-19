import 'chat_room.dart';

/// 채팅방 신고 사유. 하나만 고른다. [etc]는 내용을 함께 보낸다 (docs/api/chat.md).
enum ChatReportReason {
  spamAd,
  abuseHarassment,
  obsceneViolent,
  impersonation,
  etc;

  /// 기타 사유 내용의 최대 글자 수 (서버 제한).
  static const detailMaxLength = 100;

  static String normalizedDetail(String? value) => value?.trim() ?? '';

  /// UI와 저장소가 같은 정규화·검증을 사용한다. 다른 사유는 내용을 보내지 않는다.
  /// 길이는 기존 채팅 전송과 같은 UTF-16 코드 단위이며 초과 내용을 자르지 않는다.
  ({String? detail, ChatFailure? failure}) prepareDetail(String? value) {
    if (this != etc) return (detail: null, failure: null);
    final text = normalizedDetail(value);
    final failure = text.isEmpty
        ? ChatFailure.reportDetailRequired
        : text.length > detailMaxLength
        ? ChatFailure.invalidInput
        : null;
    return (detail: failure == null ? text : null, failure: failure);
  }
}
