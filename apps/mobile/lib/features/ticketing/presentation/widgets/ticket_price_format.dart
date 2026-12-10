String formatTicketPrice(int? price) {
  if (price == null) return '무료';
  final grouped = price.toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (match) => '${match[1]},',
  );
  return '$grouped원';
}
