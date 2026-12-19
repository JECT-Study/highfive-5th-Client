import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/presentation/widgets/contact_phone_input_formatter.dart';

void main() {
  const formatter = ContactPhoneInputFormatter();
  TextEditingValue edit(
    String text, {
    int? offset,
    TextEditingValue old = TextEditingValue.empty,
  }) => formatter.formatEditUpdate(
    old,
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset ?? text.length),
    ),
  );

  test('번호를 이어 쓸 때 010 가운데 네 자리를 옮기지 않는다', () {
    var current = TextEditingValue.empty;
    for (final digit in '01012345678'.split('')) {
      final previous = current.text;
      current = edit(previous + digit, old: current);
      expect(current.text, startsWith(previous));
      expect(current.selection.baseOffset, current.text.length);
    }
    expect(current.text, '010-1234-5678');
    for (var i = 0; i < 11; i++) {
      current = edit(
        current.text.substring(0, current.text.length - 1),
        old: current,
      );
    }
    expect(current.text, isEmpty);
    expect(current.selection.baseOffset, 0);
  });

  test('공백과 구분자가 있는 전화번호도 붙여넣고 긴 문의 번호를 잘라내지 않는다', () {
    for (final (raw, expected) in [
      ('010-1234-5678', '010-1234-5678'),
      ('+82 10 1234 5678', '010-1234-5678'),
      ('+82 (0)10-1234-5678', '010-1234-5678'),
      ('0111234567', '011-123-4567'),
      ('02.123.4567', '02-123-4567'),
      ('02 1234 5678', '02-1234-5678'),
      ('0311234567', '031-123-4567'),
      ('15881234', '1588-1234'),
      ('050712345678', '050712345678'),
    ]) {
      final result = edit(raw);
      expect(result.text, expected);
      expect(result.selection.baseOffset, expected.length);
      expect(isValidContactPhone(result.text), isTrue);
    }
  });

  test('커서가 숫자 사이를 유지하며 하이픈을 앞뒤로 지울 때 갇히지 않는다', () {
    final edited = edit('010-92345678', offset: 5);
    expect(edited.text, '010-9234-5678');
    expect(edited.selection.baseOffset, 5);
    final previous = edit('010-1234-5678', offset: 4);
    const withoutDash = '0101234-5678';
    expect(edit(withoutDash, offset: 3, old: previous).selection.baseOffset, 3);
    final forward = edit(previous.text, offset: 3);
    expect(edit(withoutDash, offset: 3, old: forward).selection.baseOffset, 4);
  });

  test('선택 방향을 유지하고 조합 중인 입력값은 바꾸지 않는다', () {
    const input = TextEditingValue(
      text: '01012345678',
      selection: TextSelection(baseOffset: 9, extentOffset: 4),
    );
    final result = formatter.formatEditUpdate(TextEditingValue.empty, input);
    expect(
      result.selection,
      const TextSelection(baseOffset: 11, extentOffset: 5),
    );
    final composing = input.copyWith(
      composing: const TextRange(start: 3, end: 6),
    );
    expect(
      formatter.formatEditUpdate(TextEditingValue.empty, composing),
      composing,
    );
  });

  test('자동 구분자로 짧은 번호를 통과시키지 않고 010은 11자리로 확인한다', () {
    for (final input in [
      '0101234567',
      '010123456789',
      '1234567',
      '---------------',
      '1' * 21,
    ]) {
      expect(isValidContactPhone(edit(input).text), isFalse);
    }
  });
}
