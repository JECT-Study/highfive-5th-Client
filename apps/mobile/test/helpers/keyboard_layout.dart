import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 짧은 화면에서 실제로 포커스를 옮긴 뒤 스크롤 영역 안의 커서와 고정 버튼을 확인한다.
Future<void> checkKeyboardLayout(
  WidgetTester tester, {
  required Key fieldKey,
  required Key actionKey,
  required String input,
}) async {
  const size = Size(404, 480);
  const safe = FakeViewPadding(top: 24, right: 84, bottom: 34);
  const keyboard = 300.0;
  tester.view
    ..physicalSize = size
    ..viewPadding = safe
    ..padding = safe;
  await tester.pumpAndSettle();
  final field = find.byKey(fieldKey);
  final scrollable = find.byType(Scrollable).first;
  if (field.evaluate().isEmpty) {
    await tester.scrollUntilVisible(field, 200, scrollable: scrollable);
  }
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.tap(field);
  await tester.pump();
  tester.view
    ..padding = const FakeViewPadding(top: 24, right: 84)
    ..viewInsets = const FakeViewPadding(bottom: keyboard);
  await tester.pumpAndSettle();

  final editable = find.descendant(
    of: field,
    matching: find.byType(EditableText),
  );
  expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
  await tester.enterText(field, input);
  await tester.pumpAndSettle();
  final entry = tester.state<EditableTextState>(editable);
  final render = entry.renderEditable;
  final caret = render
      .getLocalRectForCaret(entry.textEditingValue.selection.extent)
      .shift(render.localToGlobal(Offset.zero));
  final action = tester.getRect(find.byKey(actionKey));
  final viewport = tester.getRect(scrollable);
  expect(caret.top, greaterThanOrEqualTo(viewport.top));
  expect(caret.bottom, lessThanOrEqualTo(viewport.bottom));
  expect(viewport.top, greaterThanOrEqualTo(safe.top));
  expect(viewport.bottom, lessThanOrEqualTo(action.top));
  expect(action.bottom, lessThanOrEqualTo(size.height - keyboard));
  expect(action.right, lessThanOrEqualTo(size.width - safe.right));

  tester.view
    ..viewInsets = FakeViewPadding.zero
    ..padding = safe;
  await tester.pumpAndSettle();
  expect(tester.widget<EditableText>(editable).controller.text, input);
}
