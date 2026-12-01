/// 명세 없음: 이 값은 송금할 수 없는 합성 프리뷰 표기다.
/// 은행·계좌번호·예금주·전화번호 입력이나 외부 데이터 변환을 제공하지 않는다.
enum TicketRefundPlaceholder {
  opaque;

  String get label => 'fixture:refund:void';
}

/// 명세 없음: 명시적으로 연 상세의 수명이다. 원본 계좌 문자열은 보관하지 않는다.
/// 호출자는 값을 복사해 캐시하지 말고 표시할 때마다 [placeholder]를 읽는다.
class TicketRefundDetail {
  TicketRefundDetail(bool Function() isAvailable) : _isAvailable = isAvailable;

  bool Function()? _isAvailable;

  TicketRefundPlaceholder? get placeholder {
    final isAvailable = _isAvailable;
    if (isAvailable == null) return null;
    if (!isAvailable()) {
      forget();
      return null;
    }
    return TicketRefundPlaceholder.opaque;
  }

  /// 닫기·권한 변경·종료 시 이미 반환한 핸들도 다시 사용할 수 없게 한다.
  void forget() => _isAvailable = null;
}
