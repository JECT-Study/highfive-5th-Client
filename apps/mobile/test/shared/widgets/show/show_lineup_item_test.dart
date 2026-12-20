import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_tag.dart';
import 'package:highfive/shared/widgets/show/show_lineup_item.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  testWidgets('누르면 onTap을 부르고 버튼으로 읽힌다', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await _pump(tester, ShowLineupItem(name: '소음공장', onTap: () => taps++));

    await tester.tap(find.byType(ShowLineupItem));

    expect(taps, 1);
    expect(
      tester.getSemantics(find.byType(ShowLineupItem)),
      isSemantics(isButton: true),
    );
    semantics.dispose();
  });

  testWidgets('역할 태그는 roleLabel이 있을 때만 그린다', (tester) async {
    await _pump(tester, const ShowLineupItem(name: '소음공장'));
    expect(find.byType(AppTag), findsNothing);

    await _pump(tester, const ShowLineupItem(name: '소음공장', roleLabel: '주최'));
    expect(find.byType(AppTag), findsOneWidget);
  });

  testWidgets('셋리스트 곡마다 태그를 하나씩 그린다', (tester) async {
    await _pump(
      tester,
      const ShowLineupItem(name: '소음공장', setList: ['첫눈', '늦은 귀가', '정류장']),
    );

    expect(find.byType(AppTag), findsNWidgets(3));
  });

  testWidgets('태그 색을 넘기지 않으면 기존 채움·회색 태그, 넘기면 그 색을 쓴다', (tester) async {
    List<AppTag> tags() =>
        tester.widgetList<AppTag>(find.byType(AppTag)).toList();
    await _pump(
      tester,
      const ShowLineupItem(name: '소음공장', roleLabel: '주최', setList: ['첫눈']),
    );
    expect(tags().map((tag) => tag.style), [
      AppTagStyle.filled,
      AppTagStyle.neutral,
    ]);
    expect(tags().map((tag) => tag.backgroundColor), everyElement(isNull));
    expect(tags().map((tag) => tag.foregroundColor), everyElement(isNull));

    await _pump(
      tester,
      const ShowLineupItem(
        name: '소음공장',
        roleLabel: '주최',
        setList: ['첫눈'],
        roleTagBackgroundColor: Color(0xFF000001),
        roleTagForegroundColor: Color(0xFF000002),
        setListTagBackgroundColor: Color(0xFF000003),
      ),
    );
    expect(tags().map((tag) => tag.backgroundColor), const [
      Color(0xFF000001),
      Color(0xFF000003),
    ]);
    expect(tags().first.foregroundColor, const Color(0xFF000002));
  });

  testWidgets('채운 대기 줄은 점선 없이 카드 표면 색으로 그린다', (tester) async {
    final colors = AppTheme.light.extension<AppColors>()!;
    Finder inPlaceholder(Type type) => find.descendant(
      of: find.byType(ShowLineupPlaceholder),
      matching: find.byType(type),
    );
    bool dashed() => tester
        .widgetList<CustomPaint>(inPlaceholder(CustomPaint))
        .any((paint) => paint.foregroundPainter != null);
    Color? fill() =>
        (tester.widget<DecoratedBox>(inPlaceholder(DecoratedBox)).decoration
                as BoxDecoration)
            .color;

    await _pump(tester, const ShowLineupPlaceholder(message: '대기'));
    expect(dashed(), isTrue);
    expect(fill(), colors.backgroundNormal);

    await _pump(
      tester,
      const ShowLineupPlaceholder(message: '대기', filled: true),
    );
    expect(dashed(), isFalse);
    expect(fill(), colors.backgroundAlternative);
  });

  testWidgets('팀 추가 버튼을 누르면 onTap을 부르고, onTap이 없으면 비활성으로 읽힌다', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await _pump(
      tester,
      ShowLineupAddButton(label: '팀 추가하기', onTap: () => taps++),
    );

    await tester.tap(find.text('팀 추가하기'));
    expect(taps, 1);

    await _pump(
      tester,
      const ShowLineupAddButton(label: '팀 추가하기', onTap: null),
    );
    expect(
      tester.getSemantics(find.byType(ShowLineupAddButton)),
      isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
    );
    semantics.dispose();
  });
}
