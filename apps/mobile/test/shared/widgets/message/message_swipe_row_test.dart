import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/message/message_swipe_row.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: child)),
  ),
);

const _row = SizedBox(width: double.infinity, height: 85, child: Text('밴드'));

Future<void> _pumpDraggable(WidgetTester tester, List<bool> changes) async {
  var revealed = false;
  await _pump(
    tester,
    StatefulBuilder(
      builder: (context, setState) => MessageSwipeRow(
        revealed: revealed,
        actionLabel: '나가기',
        onAction: () {},
        onRevealedChanged: (open) {
          changes.add(open);
          setState(() => revealed = open);
        },
        child: _row,
      ),
    ),
  );
}

void main() {
  testWidgets('열렸을 때만 행동 버튼이 보이고, 누르면 onAction을 부른다', (tester) async {
    var actions = 0;
    Widget swipeRow({required bool revealed}) => MessageSwipeRow(
      revealed: revealed,
      actionLabel: '나가기',
      onAction: () => actions++,
      child: _row,
    );

    await _pump(tester, swipeRow(revealed: false));
    expect(find.text('나가기'), findsNothing);

    await _pump(tester, swipeRow(revealed: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('나가기'));

    expect(actions, 1);
  });

  testWidgets('왼쪽으로 밀면 열고, 오른쪽으로 밀면 닫으라고 알린다', (tester) async {
    final changes = <bool>[];
    await _pumpDraggable(tester, changes);

    await tester.fling(find.text('밴드'), const Offset(-200, 0), 1000);
    await tester.pumpAndSettle();
    await tester.fling(find.text('밴드'), const Offset(200, 0), 1000);
    await tester.pumpAndSettle();

    expect(changes, [true, false]);
  });

  testWidgets('줄이 손가락을 따라 이동하고 천천히 밀고 멈춰도 열린다', (tester) async {
    final changes = <bool>[];
    await _pumpDraggable(tester, changes);
    final title = find.text('밴드');
    final origin = tester.getTopLeft(title);
    final gesture = await tester.startGesture(tester.getCenter(title));
    await gesture.moveBy(
      const Offset(-60, 0),
      timeStamp: const Duration(milliseconds: 150),
    );
    await tester.pump();
    final moved = origin.dx - tester.getTopLeft(title).dx;
    expect(moved, greaterThan(0));
    await gesture.moveBy(
      const Offset(-140, 0),
      timeStamp: const Duration(milliseconds: 400),
    );
    await tester.pump();
    expect(origin.dx - tester.getTopLeft(title).dx, greaterThan(moved));
    expect(changes, isEmpty);
    await gesture.moveBy(
      Offset.zero,
      timeStamp: const Duration(milliseconds: 600),
    );
    await gesture.up(timeStamp: const Duration(milliseconds: 620));
    await tester.pumpAndSettle();
    expect(changes, [true]);
    expect(find.text('나가기').hitTestable(), findsOneWidget);
  });

  testWidgets('짧은 드래그와 포인터 취소는 원래 위치로 돌아간다', (tester) async {
    final changes = <bool>[];
    await _pumpDraggable(tester, changes);
    final title = find.text('밴드');
    final origin = tester.getTopLeft(title);
    final short = await tester.startGesture(tester.getCenter(title));
    await short.moveBy(
      const Offset(-25, 0),
      timeStamp: const Duration(milliseconds: 200),
    );
    await short.up(timeStamp: const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(title), origin);

    final canceled = await tester.startGesture(tester.getCenter(title));
    await canceled.moveBy(const Offset(-200, 0));
    await canceled.cancel();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(title), origin);
    expect(changes, isEmpty);
    expect(find.text('나가기'), findsNothing);
  });

  testWidgets('목록을 세로로 스크롤하면 행이 열리지 않는다', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final changes = <bool>[];
    await _pump(
      tester,
      ListView(
        controller: scroll,
        children: [
          for (var i = 0; i < 12; i++)
            MessageSwipeRow(
              actionLabel: '나가기',
              onAction: () {},
              onRevealedChanged: changes.add,
              child: _row,
            ),
        ],
      ),
    );
    await tester.drag(find.text('밴드').at(2), const Offset(-5, -160));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(changes, isEmpty);
    expect(find.text('나가기'), findsNothing);
  });

  testWidgets('행을 밀지 않고도 접근성 동작으로 나가기를 요청할 수 있다', (tester) async {
    var actions = 0;
    await _pump(
      tester,
      MessageSwipeRow(
        actionLabel: '나가기',
        onAction: () => actions++,
        onRevealedChanged: (_) {},
        child: _row,
      ),
    );
    final id = CustomSemanticsAction.getIdentifier(
      const CustomSemanticsAction(label: '나가기'),
    );
    final row = find.semantics.byPredicate(
      (node) =>
          node.getSemanticsData().customSemanticsActionIds?.contains(id) ??
          false,
    );
    tester.semantics.performAction(row, SemanticsAction.customAction, args: id);
    expect(actions, 1);
    expect(find.text('나가기'), findsNothing);
  });
}
