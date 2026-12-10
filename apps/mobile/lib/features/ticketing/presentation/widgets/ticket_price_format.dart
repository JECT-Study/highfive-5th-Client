/// `375000` → `375,000`. 금액 숫자와 단위를 다른 글자 크기로 보일 때 쓴다.
String formatTicketAmount(int amount) => amount.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (match) => '${match[1]},',
);

String formatTicketPrice(int? price) {
  if (price == null) return '무료';
  return '${formatTicketAmount(price)}원';
}
