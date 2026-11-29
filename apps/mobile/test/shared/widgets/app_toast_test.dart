import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_toast.dart';

const _duration = Duration(seconds: 4);

/// 버튼을 누르면 [onTap]으로 토스트를 띄운다.
Future<void> _pumpLauncher(
  WidgetTester tester,
  AppToastHandle Function(BuildContext context) onTap,
) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => onTap(context),
          child: const Text('open'),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('정한 시간이 지나면 사라진다', (tester) async {
    await _pumpLauncher(
      tester,
      (context) => showAppToast(context, message: '안내', duration: _duration),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    expect(find.byType(AppToast), findsOneWidget);

    await tester.pump(_duration);

    expect(find.byType(AppToast), findsNothing);
  });

  testWidgets('dismiss로 바로 닫는다', (tester) async {
    late AppToastHandle handle;
    await _pumpLauncher(
      tester,
      (context) => handle = showAppToast(context, message: '안내'),
    );
    await tester.tap(find.text('open'));
    await tester.pump();

    handle.dismiss();
    await tester.pump();

    expect(find.byType(AppToast), findsNothing);
    expect(handle.isShowing, isFalse);
  });

  testWidgets('새 토스트를 띄우면 이전 것은 닫는다', (tester) async {
    final handles = <AppToastHandle>[];
    await _pumpLauncher(tester, (context) {
      final handle = showAppToast(context, message: '${handles.length}');
      handles.add(handle);
      return handle;
    });
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.tap(find.text('open'));
    await tester.pump();

    expect(find.byType(AppToast), findsOneWidget);
    expect(handles.first.isShowing, isFalse);
    expect(handles.last.isShowing, isTrue);
    handles.last.dismiss();
  });

  testWidgets('오른쪽 칸을 누를 수 있다', (tester) async {
    var undone = false;
    await _pumpLauncher(
      tester,
      (context) => showAppToast(
        context,
        message: '링크를 삭제했어요.',
        trailing: GestureDetector(
          onTap: () => undone = true,
          child: const Text('되돌리기'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();

    await tester.tap(find.text('되돌리기'));

    expect(undone, isTrue);
    await tester.pump(_duration);
  });
}
