import 'package:json_annotation/json_annotation.dart';

/// 상세 GET의 상태. 기존 미리보기에서 쓰는 초안 값도 유지한다.
enum ConcertStatus {
  @JsonValue('PREPARING')
  preparing,
  @JsonValue('ENDED')
  ended,
  @JsonValue('BEFORE_RECRUIT')
  beforeRecruit,
  @JsonValue('RECRUITING')
  recruiting,
  @JsonValue('SELLING')
  selling,
  @JsonValue('SALE_PAUSED')
  salePaused,
  @JsonValue('SALE_CLOSED')
  saleClosed,

  /// 새 서버 코드를 기존 상태로 해석하지 않는다.
  unknown,
}
