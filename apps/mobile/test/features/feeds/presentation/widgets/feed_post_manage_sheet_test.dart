import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/feeds/presentation/widgets/feed_post_manage_sheet.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';

/// 버튼 하나로 [open]을 띄우는 화면.
Future<void> _pump(
  WidgetTester tester,
  Future<void> Function(BuildContext context) open,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.concertDark,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => open(context),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Color? _labelColor(WidgetTester tester, Key rowKey) => tester
    .widget<Text>(
      find.descendant(of: find.byKey(rowKey), matching: find.byType(Text)),
    )
    .style!
    .color;

void main() {
  const colors = AppColors.concertDark;

  testWidgets('글 더보기 시트의 삭제는 흰 글자다 (Figma 3104:58686)', (tester) async {
    await _pump(
      tester,
      (context) =>
          showFeedPostManageSheet(context, canNotice: true, isNotice: false),
    );

    final delete = FeedPostManageSheet.choiceKey(FeedPostManageChoice.delete);
    expect(_labelColor(tester, delete), colors.labelNormal);
    expect(
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.notice)),
      findsOneWidget,
    );
  });

  testWidgets('댓글 더보기 시트의 삭제는 빨간 글자다 (Figma 3104:58989)', (tester) async {
    await _pump(tester, confirmFeedCommentDelete);

    expect(
      _labelColor(tester, FeedPostManageSheet.commentDeleteKey),
      colors.statusDestructive,
    );
  });
}
