import 'package:flutter/services.dart';

/// 주최 측 연락처는 휴대폰 외에 유선번호·대표번호도 허용한다.
/// 자동으로 붙인 구분자가 부족한 숫자 자릿수를 채우지 않도록 따로 검사한다.
bool isValidContactPhone(String value) {
  if (!RegExp(r'^[0-9-]{8,20}$').hasMatch(value)) return false;
  final digits = value.replaceAll('-', '');
  if (digits.startsWith('010')) return digits.length == 11;
  if (RegExp(r'^01[16789]').hasMatch(digits)) {
    return digits.length == 10 || digits.length == 11;
  }
  return digits.length >= 8;
}

class ContactPhoneInputFormatter extends TextInputFormatter {
  const ContactPhoneInputFormatter();

  static String _digits(String value) => value
      .trimLeft()
      .replaceFirst(RegExp(r'^\+82[\s.-]*(?:\(0\)|0)?'), '0')
      .replaceAll(RegExp(r'\D'), '');

  static String _format(String digits) {
    final length = digits.length;
    // 긴 안심번호 등은 휴대폰 자릿수에 맞춰 자르지 않는다.
    if (length > 11) return digits;
    if (digits.startsWith('1') && length <= 8) {
      return length <= 4
          ? digits
          : '${digits.substring(0, 4)}-${digits.substring(4)}';
    }
    final prefix = digits.startsWith('02') ? 2 : 3;
    if (length <= prefix) return digits;
    final middle = digits.startsWith('010') || length > prefix + 7 ? 4 : 3;
    final split = prefix + middle;
    final head = digits.substring(0, prefix);
    if (length <= split) return '$head-${digits.substring(prefix)}';
    return '$head-${digits.substring(prefix, split)}-${digits.substring(split)}';
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!newValue.composing.isCollapsed) return newValue;
    final raw = newValue.text;
    final digits = _digits(raw);
    final formatted = _format(digits);
    if (raw == formatted) return newValue;

    // 구분자 개수가 달라져도 커서 앞의 숫자 개수와 선택 방향을 유지한다.
    int offset(int index) {
      if (index < 0 || index >= raw.length) return formatted.length;
      final count = _digits(raw.substring(0, index)).length;
      var position = 0;
      for (var i = 0; i < count && position < formatted.length; position++) {
        if (formatted[position] != '-') i++;
      }
      // Delete로 구분자를 지웠을 때 다음 Delete가 같은 위치에서 멈추지 않게 한다.
      if (formatted == oldValue.text &&
          raw.length + 1 == formatted.length &&
          oldValue.selection.isCollapsed &&
          oldValue.selection.baseOffset == index &&
          position < formatted.length &&
          formatted[position] == '-') {
        position++;
      }
      return position;
    }

    final selection = newValue.selection;
    return TextEditingValue(
      text: formatted,
      selection: selection.copyWith(
        baseOffset: offset(selection.baseOffset),
        extentOffset: offset(selection.extentOffset),
      ),
    );
  }
}
