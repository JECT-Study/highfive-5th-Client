import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/my_page/presentation/views/contact_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_notice.dart';

/// 띄우고 전화·링크 열기 요청을 돌려받는다. [opens]가 false면 열지 못한 것으로 답한다.
Future<List<String>> _pump(WidgetTester tester, {bool opens = true}) async {
  final calls = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.concertDark,
      home: ContactView(
        onBack: () {},
        openDialer: (number) async {
          calls.add('tel $number');
          return opens;
        },
        openLink: (url) async {
          calls.add('web $url');
          return opens;
        },
      ),
    ),
  );
  return calls;
}

void main() {
  testWidgets('전화 줄은 전화 앱을, 오픈채팅 줄은 링크를 연다', (tester) async {
    final calls = await _pump(tester);

    await tester.tap(find.byKey(ContactView.phoneRowKey));
    await tester.pump();
    await tester.tap(find.byKey(ContactView.openChatRowKey));
    await tester.pump();

    expect(calls, [
      'tel ${ContactView.phoneNumber}',
      'web ${ContactView.openChatUrl}',
    ]);
    expect(find.byType(AppNotice), findsNothing);
  });

  testWidgets('열지 못하면 번호를 복사하고 안내한다', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _pump(tester, opens: false);

    await tester.tap(find.byKey(ContactView.phoneRowKey));
    await tester.pumpAndSettle();

    expect(copied, ContactView.phoneNumber);
    expect(find.byType(AppNotice), findsOneWidget);
  });
}
