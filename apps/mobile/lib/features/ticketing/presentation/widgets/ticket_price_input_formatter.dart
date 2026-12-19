import 'package:flutter/services.dart';

import 'ticket_price_format.dart';

/// 금액을 원 단위로 묶는다. 소수점·음수 등의 잘못된 입력은 금액을 바꾸지 않고
/// 폼에서 오류로 표시하도록 원문을 남긴다.
class TicketPriceInputFormatter extends TextInputFormatter {
  const TicketPriceInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!newValue.composing.isCollapsed) return newValue;
    final raw = newValue.text;
    final digits = raw.replaceAll(',', '');
    if (!RegExp(r'^\d{1,10}$').hasMatch(digits)) return newValue;
    final formatted = formatTicketAmount(int.parse(digits));
    if (formatted == raw) return newValue;

    int offset(int index) {
      if (index < 0 || index >= raw.length) return formatted.length;
      // 커서 오른쪽의 숫자 개수는 콤마나 앞쪽의 0을 제거해도 그대로다.
      var right = raw.substring(index).replaceAll(',', '').length;
      var position = formatted.length;
      while (position > 0 && right > 0) {
        if (formatted[--position] != ',') right--;
      }
      // 콤마를 Backspace로 지웠다면 커서를 콤마 앞으로 보낸다.
      if (position > 0 &&
          formatted[position - 1] == ',' &&
          oldValue.text == formatted &&
          oldValue.selection.baseOffset == index + 1) {
        position--;
      }
      return position;
    }

    return TextEditingValue(
      text: formatted,
      selection: newValue.selection.copyWith(
        baseOffset: offset(newValue.selection.baseOffset),
        extentOffset: offset(newValue.selection.extentOffset),
      ),
    );
  }
}
