import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_icon.dart';
import 'package:highfive/shared/widgets/app_tag.dart';
import 'package:highfive/shared/widgets/list/show_list_item.dart';

Finder _iconOf(AppIcons icon) => find.byWidgetPredicate(
  (widget) => widget is AppIcon && widget.icon == icon,
);

/// 찜하지 않은 줄의 아이콘 (Figma IconBookmark Line).
final _bookmarkIcon = _iconOf(AppIcons.bookmarkLine);

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: child)),
  ),
);

const _bookmark = ValueKey('showListItem_bookmark');

void main() {
  testWidgets('줄을 누르면 onTap을 부른다', (tester) async {
    var taps = 0;
    await _pump(tester, ShowListItem(title: '오합지졸2', onTap: () => taps++));

    await tester.tap(find.text('오합지졸2'));

    expect(taps, 1);
  });

  testWidgets('찜 아이콘을 누르면 바뀔 값으로 onBookmarkChanged를 부르고 줄의 onTap은 부르지 않는다', (
    tester,
  ) async {
    var taps = 0;
    final changes = <bool>[];
    await _pump(
      tester,
      ShowListItem(
        title: '오합지졸2',
        onTap: () => taps++,
        onBookmarkChanged: changes.add,
      ),
    );

    // 아이콘 위에 누르는 영역(44)이 겹쳐 있으므로 아이콘이 보이는 자리를 누른다.
    await tester.tapAt(tester.getCenter(_bookmarkIcon));

    expect(changes, [true]);
    expect(taps, 0);
  });

  testWidgets('찜 여부를 접근성 정보로 알린다', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final bookmarked in [false, true]) {
      await _pump(
        tester,
        ShowListItem(
          title: '오합지졸2',
          bookmarked: bookmarked,
          bookmarkSemanticLabel: '찜하기',
          onBookmarkChanged: (_) {},
        ),
      );
      expect(
        tester.getSemantics(find.byKey(_bookmark)),
        isSemantics(
          isButton: true,
          isToggled: bookmarked,
          hasToggledState: true,
        ),
        reason: 'bookmarked=$bookmarked',
      );
    }
    semantics.dispose();
  });

  testWidgets('onBookmarkChanged가 없으면 찜 아이콘을 눌러도 줄의 onTap만 불린다', (
    tester,
  ) async {
    var taps = 0;
    await _pump(tester, ShowListItem(title: '오합지졸2', onTap: () => taps++));

    await tester.tap(_bookmarkIcon);

    expect(taps, 1);
    expect(find.byKey(_bookmark), findsNothing);
  });

  testWidgets('찜했으면 채운 아이콘, 아니면 선 아이콘이다 (Figma IconBookmark Fill·Line)', (
    tester,
  ) async {
    await _pump(tester, const ShowListItem(title: '오합지졸2', bookmarked: true));
    expect(_iconOf(AppIcons.bookmark), findsOneWidget);
    expect(_iconOf(AppIcons.bookmarkLine), findsNothing);

    await _pump(tester, const ShowListItem(title: '오합지졸2'));
    expect(_iconOf(AppIcons.bookmarkLine), findsOneWidget);
    expect(_iconOf(AppIcons.bookmark), findsNothing);
  });

  testWidgets('상태 태그는 네모 태그로 모양을 따른다 (Figma TagSquare)', (tester) async {
    await _pump(
      tester,
      const ShowListItem(
        title: '오합지졸2',
        statusTags: [
          (label: '마감', style: AppTagStyle.neutral),
          (label: 'D-10', style: AppTagStyle.outlined),
        ],
      ),
    );

    final tags = tester.widgetList<AppTag>(find.byType(AppTag)).toList();
    expect(tags.map((tag) => (tag.label, tag.style)), [
      ('마감', AppTagStyle.neutral),
      ('D-10', AppTagStyle.outlined),
    ]);
  });
}
