import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/app_toast.dart';

void main() {
  testWidgets('토스트는 공통 Notice 모양으로 뜨고, 새 토스트가 앞의 것을 바꾼다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  key: const ValueKey('first'),
                  onPressed: () => showAppToast(context, '첫 안내'),
                  child: const Text('1'),
                ),
                TextButton(
                  key: const ValueKey('second'),
                  onPressed: () => showAppToast(context, '두 번째 안내'),
                  child: const Text('2'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('first')));
    await tester.pumpAndSettle();
    expect(find.byType(AppNotice), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('second')));
    await tester.pumpAndSettle();
    final notice = tester.widget<AppNotice>(find.byType(AppNotice));
    expect(notice.message, '두 번째 안내');
  });
}
