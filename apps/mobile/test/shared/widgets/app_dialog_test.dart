import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_component_tokens.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';

/// 버튼을 누르면 다이얼로그를 띄우고, 돌려받은 값을 [onResult]로 넘긴다.
Future<void> _pumpLauncher(WidgetTester tester, ValueChanged<bool> onResult) =>
    tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => onResult(
                await showAppDialog(
                  context,
                  title: '공고를 삭제할까요?',
                  confirmLabel: '삭제',
                  cancelLabel: '취소',
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('다크 강조 팝업에서 나가기와 취소 버튼을 구분하고 모바일 폭을 활용한다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 812);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.concertDark,
        home: const Scaffold(
          body: AppDialog(
            title: 'title',
            confirmLabel: 'confirm',
            cancelLabel: 'cancel',
            destructive: true,
            raisedSurface: true,
          ),
        ),
      ),
    );
    final colors = tester.element(find.byType(AppDialog)).colors;
    final surface = find.descendant(
      of: find.byType(Dialog),
      matching: find.byWidgetPredicate(
        (widget) => widget is Material && widget.type == MaterialType.card,
      ),
    );
    expect(tester.getSize(surface).width, AppDialogTokens.width);
    Color? buttonFill(AppButtonVariant variant) => tester
        .widget<Material>(
          find.descendant(
            of: find.byWidgetPredicate(
              (widget) => widget is AppButton && widget.variant == variant,
            ),
            matching: find.byType(Material),
          ),
        )
        .color;
    expect(buttonFill(AppButtonVariant.weak), colors.fillStrong);
    expect(buttonFill(AppButtonVariant.danger), colors.statusDestructive);
  });

  testWidgets('확인을 누르면 true를 돌려준다', (tester) async {
    bool? result;
    await _pumpLauncher(tester, (v) => result = v);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();

    expect(result, isTrue);
    expect(find.byType(AppDialog), findsNothing);
  });

  testWidgets('취소를 누르거나 바깥을 누르면 false를 돌려준다', (tester) async {
    bool? result;
    await _pumpLauncher(tester, (v) => result = v);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(result, isFalse);

    result = null;
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('안내 띠와 빨간 글자는 가운데 정렬로 보인다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: AppDialog(
            title: 'title',
            message: 'message',
            warning: 'warning',
            notice: 'notice',
            confirmLabel: 'ok',
          ),
        ),
      ),
    );

    for (final text in ['warning', 'notice']) {
      expect(
        tester.widget<Text>(find.text(text)).textAlign,
        TextAlign.center,
        reason: text,
      );
    }
  });

  testWidgets('안내 띠가 없으면 띠를 그리지 않는다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: AppDialog(title: 'title', confirmLabel: 'ok'),
        ),
      ),
    );

    expect(find.byType(Container), findsNothing);
  });
}
