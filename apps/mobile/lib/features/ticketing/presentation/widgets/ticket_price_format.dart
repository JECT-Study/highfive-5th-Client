/// `375000` → `375,000`. 금액 숫자와 단위를 다른 글자 크기로 보일 때 쓴다.
String formatTicketAmount(int amount) => amount.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (match) => '${match[1]},',
);

String formatTicketPrice(int? price) {
  if (price == null) return '무료';
  return '${formatTicketAmount(price)}원';
}

/// 시간대가 없는 서버의 마감 시각은 한국 시간이다.
String ticketClosingTime(DateTime instant) {
  final local = _korea(instant);
  return '${_two(local.month)}.${_two(local.day)} ${_hourMinute(local)}';
}

/// 공연 당일 QR처럼 한국 시간으로 [now]와 같은 날이면 날짜 대신 '오늘'을 쓴다.
String ticketClosingDay(DateTime instant, DateTime now) {
  final local = _korea(instant);
  final today = _korea(now);
  return local.year == today.year &&
          local.month == today.month &&
          local.day == today.day
      ? '오늘 ${_hourMinute(local)}'
      : ticketClosingTime(instant);
}

DateTime _korea(DateTime instant) =>
    instant.toUtc().add(const Duration(hours: 9));

String _two(int value) => value.toString().padLeft(2, '0');

String _hourMinute(DateTime local) =>
    '${_two(local.hour)}:${_two(local.minute)}';
