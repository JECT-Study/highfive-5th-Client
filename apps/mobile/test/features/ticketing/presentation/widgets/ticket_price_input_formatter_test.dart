import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_price_input_formatter.dart';

void main() {
  const formatter = TicketPriceInputFormatter();
  TextEditingValue input(String text, int cursor) => TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: cursor),
  );

  test('중간에 숫자를 넣어도 커서가 입력한 숫자 뒤에 남는다', () {
    final edit = formatter.formatEditUpdate(
      input('12,345', 1),
      input('192,345', 2),
    );
    expect(edit, input('192,345', 2));
    final regrouped = formatter.formatEditUpdate(
      input('192,345', 1),
      input('1892,345', 2),
    );
    expect(regrouped, input('1,892,345', 3));
  });

  test('콤마 양쪽에서 지우면 커서가 구분자를 지나간다', () {
    final removed = input('15000', 2);
    final backspace = formatter.formatEditUpdate(input('15,000', 3), removed);
    final delete = formatter.formatEditUpdate(input('15,000', 2), removed);
    expect(backspace, input('15,000', 2));
    expect(delete, input('15,000', 3));
  });

  test('소수점, 음수, 문자가 포함된 붙여넣기는 임의로 숫자로 변환하지 않는다', () {
    for (final raw in ['1.5', '-2000', '1만원']) {
      final value = input(raw, raw.length);
      expect(formatter.formatEditUpdate(TextEditingValue.empty, value), value);
    }
  });
}
