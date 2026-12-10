import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_component_tokens.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_text_field.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: child)),
  ),
);

InputDecoration _decoration(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).decoration!;

void main() {
  testWidgets('다크 테마의 기본 입력은 카드 표면에 그려지고 잘못된 값에는 오류 테두리가 생긴다', (tester) async {
    final theme = AppTheme.concertDark;
    final colors = theme.extension<AppColors>()!;
    for (final invalid in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(body: AppTextField(invalid: invalid)),
        ),
      );
      final decoration = _decoration(tester);
      final outline = decoration.enabledBorder! as OutlineInputBorder;
      expect(decoration.fillColor, colors.raisedSurface);
      expect(
        outline.borderSide.color,
        invalid ? colors.statusDestructive : colors.controlBorder,
      );
    }
  });

  testWidgets('입력칸 밖을 누르면 키보드를 내리고, 다른 입력칸을 누르면 그 칸으로 옮긴다', (tester) async {
    final first = FocusNode();
    final second = FocusNode();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Column(
            children: [
              AppTextField(focusNode: first),
              AppTextField(focusNode: second),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    expect(first.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.byType(TextField).last);
    await tester.pump();
    expect(second.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    // 화면 아래 빈 곳.
    await tester.tapAt(const Offset(10, 590));
    await tester.pump();
    expect(second.hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('입력하면 onChanged로 값을 넘긴다', (tester) async {
    String? value;
    await _pump(tester, AppTextField(onChanged: (v) => value = v));

    await tester.enterText(find.byType(TextField), '하이파이브');

    expect(value, '하이파이브');
  });

  testWidgets('비활성이면 입력되지 않는다', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await _pump(tester, AppTextField(controller: controller, enabled: false));

    await tester.enterText(find.byType(TextField), '하이파이브');

    expect(controller.text, isEmpty);
  });

  testWidgets('오류면 테두리를 statusDestructive로 바꾼다', (tester) async {
    await _pump(tester, const AppTextField(invalid: true));

    final border = _decoration(tester).enabledBorder! as OutlineInputBorder;
    expect(border.borderSide.color, AppColors.light.statusDestructive);
  });

  testWidgets('높이는 Input 토큰을 따른다', (tester) async {
    await _pump(tester, const SizedBox(width: 335, child: AppTextField()));

    expect(
      tester.getSize(find.byType(AppTextField)).height,
      AppInputTokens.height,
    );
  });

  // V3 Input Fill/서브텍스트(1959:20282, 인스턴스 2216:135334):
  // 높이 56, 줄상자 17, 값·보조행 간격 4, 보조행 Body-1(R) label.neutral.
  testWidgets('보조행은 테두리 안 입력값 아래 4 간격이고 입력·포커스는 그대로다', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    String? changed;
    await _pump(
      tester,
      SizedBox(
        width: 335,
        child: AppTextField(
          controller: controller,
          focusNode: focusNode,
          subtext: '서울 마포구',
          onChanged: (value) => changed = value,
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '공연장');

    expect(controller.text, '공연장');
    expect(changed, '공연장');
    expect(focusNode.hasFocus, isTrue);
    expect(find.text('서울 마포구'), findsOneWidget);

    final field = tester.getRect(find.byType(AppTextField));
    final value = tester.getRect(find.byType(EditableText));
    final subtext = tester.getRect(find.text('서울 마포구'));
    expect(field.height, AppInputTokens.subtextHeight);
    expect(value.height, AppInputTokens.subtextLineHeight);
    expect(subtext.top - value.bottom, 4);
    expect(subtext.bottom, lessThan(field.bottom));
    expect(
      _decoration(tester).helperStyle!.color,
      AppColors.light.labelNeutral,
    );
  });

  // V3 Input 2Fill(1701:13048): 간격 8, 값 Body-1(M).
  testWidgets('검색형은 간격 8에 Medium 글꼴이고 지우기 suffix가 동작한다', (tester) async {
    final controller = TextEditingController(text: '검색어');
    addTearDown(controller.dispose);
    await _pump(
      tester,
      SizedBox(
        width: 335,
        child: AppTextField(
          controller: controller,
          variant: AppTextFieldVariant.search,
          prefix: const SizedBox.square(
            key: ValueKey('search_prefix'),
            dimension: 24,
          ),
          suffix: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.clear,
            child: const SizedBox.square(
              key: ValueKey('search_clear'),
              dimension: 20,
            ),
          ),
        ),
      ),
    );

    final text = tester.getRect(find.byType(EditableText));
    final prefix = tester.getRect(find.byKey(const ValueKey('search_prefix')));
    final suffix = tester.getRect(find.byKey(const ValueKey('search_clear')));
    expect(text.left - prefix.right, AppInputTokens.searchGap);
    expect(suffix.left - text.right, AppInputTokens.searchGap);
    expect(
      tester.widget<TextField>(find.byType(TextField)).style!.fontWeight,
      FontWeight.w500,
    );

    await tester.tap(find.byKey(const ValueKey('search_clear')));
    await tester.pump();

    expect(controller.text, isEmpty);
  });

  // Figma Input(1501:10747 글자 x=15, 654:5752 앞 아이콘 x=15 · 글자 x=49)과
  // 웹 TextField(border-box)처럼 여백 토큰은 1px 테두리 안쪽에서 잰다.
  testWidgets('글자·아이콘은 테두리 안쪽 Input 여백·간격에 둔다', (tester) async {
    const border = 1.0;
    const icon = 24.0;
    const inset = AppInputTokens.paddingX + border;
    Rect rectOf(Finder finder) => tester.getRect(finder);

    await _pump(
      tester,
      const SizedBox(width: 335, child: AppTextField(hintText: '이름')),
    );
    var field = rectOf(find.byType(AppTextField));
    var text = rectOf(find.byType(EditableText));
    expect(text.left - field.left, inset);
    expect(field.right - text.right, inset);

    await _pump(
      tester,
      const SizedBox(
        width: 335,
        child: AppTextField(
          hintText: '검색',
          prefix: SizedBox.square(key: ValueKey('prefix'), dimension: icon),
          suffix: SizedBox.square(key: ValueKey('suffix'), dimension: icon),
        ),
      ),
    );
    field = rectOf(find.byType(AppTextField));
    text = rectOf(find.byType(EditableText));
    final prefix = rectOf(find.byKey(const ValueKey('prefix')));
    final suffix = rectOf(find.byKey(const ValueKey('suffix')));
    expect(prefix.left - field.left, inset);
    expect(text.left - prefix.right, AppInputTokens.gap);
    expect(suffix.left - text.right, AppInputTokens.gap);
    expect(field.right - suffix.right, inset);
  });

  // PR #53 P2-a: 보조문구형 상자 56 전체가 탭 영역이다(A8 최소 44).
  // 테두리 여백을 눌러도 입력에 포커스되고, readOnly면 onTap이 온다.
  testWidgets('보조문구형은 테두리 여백을 눌러도 포커스된다', (tester) async {
    await _pump(
      tester,
      const SizedBox(width: 335, child: AppTextField(subtext: '서울 마포구')),
    );

    final field = tester.getRect(find.byType(AppTextField));
    await tester.tapAt(Offset(field.center.dx, field.top + 4));
    await tester.pump();

    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
  });

  testWidgets('보조문구형 readOnly는 테두리 여백을 눌러도 onTap이 온다', (tester) async {
    var taps = 0;
    await _pump(
      tester,
      SizedBox(
        width: 335,
        child: AppTextField(
          subtext: '서울 마포구',
          readOnly: true,
          onTap: () => taps++,
        ),
      ),
    );

    final field = tester.getRect(find.byType(AppTextField));
    await tester.tapAt(Offset(field.left + 7, field.center.dy));
    await tester.pump();

    expect(taps, 1);
  });

  testWidgets('보조문구형 suffix 버튼은 자기 탭을 그대로 받는다', (tester) async {
    var cleared = 0;
    var fieldTaps = 0;
    await _pump(
      tester,
      SizedBox(
        width: 335,
        child: AppTextField(
          subtext: '서울 마포구',
          onTap: () => fieldTaps++,
          suffix: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => cleared++,
            child: const SizedBox.square(key: ValueKey('clear'), dimension: 20),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('clear')));
    await tester.pump();

    expect(cleared, 1);
    expect(fieldTaps, 0);
  });

  testWidgets('보조문구형 비활성은 눌러도 포커스되지 않는다', (tester) async {
    await _pump(
      tester,
      const SizedBox(
        width: 335,
        child: AppTextField(subtext: '서울 마포구', enabled: false),
      ),
    );

    final field = tester.getRect(find.byType(AppTextField));
    await tester.tapAt(Offset(field.center.dx, field.top + 4));
    await tester.pump();

    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isFalse,
    );
  });

  // PR #53 P2-b: 56은 최소 높이. 글자 확대에서 두 행이 잘리지 않고 상자가 늘어난다.
  testWidgets('보조문구형은 글자 확대 시 잘리지 않고 높이가 늘어난다', (tester) async {
    await _pump(
      tester,
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: const SizedBox(
          width: 335,
          child: AppTextField(subtext: '서울 마포구'),
        ),
      ),
    );

    expect(
      tester.getSize(find.byType(AppTextField)).height,
      greaterThan(AppInputTokens.subtextHeight),
    );
  });

  // PR #53 P2-c: 보조행은 별도 시맨틱 노드가 아니라 입력창 노드로 읽힌다(웹 aria-describedby 대응).
  testWidgets('보조행은 입력창 시맨틱 노드에 합쳐 읽힌다', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      const SizedBox(width: 335, child: AppTextField(subtext: '서울 마포구')),
    );

    expect(
      tester.getSemantics(find.byType(EditableText)),
      isSemantics(isTextField: true, label: '서울 마포구'),
    );
    handle.dispose();
  });
}
