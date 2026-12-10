import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/sdk/mail_composer.dart';
import 'package:highfive/features/auth/models/account_restriction.dart';
import 'package:highfive/features/auth/presentation/views/account_restricted_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';

Future<List<String>> _pump(
  WidgetTester tester,
  AccountRestriction restriction, {
  bool mailOpens = true,
  VoidCallback? onClose,
}) async {
  final mailed = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.concertDark,
      home: AccountRestrictedView(
        restriction: restriction,
        onClose: onClose ?? () {},
        openMail: (address, {subject, body}) async {
          mailed.add(address);
          return mailOpens;
        },
      ),
    ),
  );
  return mailed;
}

String? _text(WidgetTester tester, Key key) =>
    tester.widget<Text>(find.byKey(key)).data;

void main() {
  testWidgets('서버가 준 사유·기간·이메일을 보이고 그 이메일로 문의 메일을 연다', (tester) async {
    final until = DateTime(2099, 1, 5, 23, 59, 59);
    final mailed = await _pump(
      tester,
      AccountRestriction(
        reason: '욕설',
        until: until,
        contactEmail: 'ops@example.com',
      ),
    );

    expect(_text(tester, AccountRestrictedView.reasonKey), '욕설');
    expect(
      _text(tester, AccountRestrictedView.periodKey),
      AccountRestrictedView.periodLabel(until),
    );
    expect(_text(tester, AccountRestrictedView.emailKey), 'ops@example.com');

    await tester.tap(find.byKey(AccountRestrictedView.contactKey));
    await tester.pumpAndSettle();

    expect(mailed, ['ops@example.com']);
    expect(find.byType(AppDialog), findsNothing);
  });

  testWidgets('문의 이메일이 없으면 앱의 운영자 이메일을 쓰고, 메일 앱이 없으면 주소를 안내한다', (tester) async {
    final mailed = await _pump(
      tester,
      const AccountRestriction(reason: '욕설'),
      mailOpens: false,
    );

    expect(_text(tester, AccountRestrictedView.emailKey), supportEmailAddress);
    expect(
      _text(tester, AccountRestrictedView.periodKey),
      AccountRestrictedView.periodLabel(null),
    );

    await tester.tap(find.byKey(AccountRestrictedView.contactKey));
    await tester.pumpAndSettle();

    expect(mailed, [supportEmailAddress]);
    expect(find.byType(AppDialog), findsOneWidget);
  });

  testWidgets('로그아웃을 누르면 안내를 닫는다', (tester) async {
    var closed = 0;
    await _pump(
      tester,
      const AccountRestriction(reason: '욕설'),
      onClose: () => closed++,
    );

    await tester.tap(find.byKey(AccountRestrictedView.closeKey));

    expect(closed, 1);
  });
}
