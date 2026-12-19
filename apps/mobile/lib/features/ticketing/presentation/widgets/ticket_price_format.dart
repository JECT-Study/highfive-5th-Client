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
  final local = instant.toUtc().add(const Duration(hours: 9));
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(local.month)}.${two(local.day)} ${two(local.hour)}:${two(local.minute)}';
}
