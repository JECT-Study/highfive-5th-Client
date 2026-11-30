import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_sharing_preview.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_notice.dart';

Future<void> _pump(
  WidgetTester tester, {
  TicketRole role = TicketRole.organizer,
  VoidCallback? onReturn,
}) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: TicketSharingPreview(role: role, onReturn: onReturn ?? () {}),
    ),
  ),
);

Finder _key(String suffix) => find.byKey(ValueKey('ticketSharing_$suffix'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final writes = <String>[];

  setUp(() {
    writes.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final arguments = call.arguments as Map<Object?, Object?>;
            writes.add(arguments['text']! as String);
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('명시적으로 복사할 때만 화면에 미리 본 비 URL 견본을 복사한다', (tester) async {
    await _pump(tester);
    expect(writes, isEmpty);
    final preview = tester.widget<Text>(_key('payload')).data!;

    await tester.ensureVisible(_key('copy'));
    await tester.tap(_key('copy'));
    await tester.pumpAndSettle();

    expect(writes, [preview]);
    expect(preview, isNot(contains('://')));
    expect(preview, isNot(contains('app.link')));
    expect(_key('copyNotice'), findsOneWidget);
  });

  testWidgets('실제 전송과 QR 저장은 비활성이며 각각 사유를 표시한다', (tester) async {
    await _pump(tester);

    for (final suffix in ['share', 'saveQr', 'shareQr']) {
      expect(tester.widget<AppButton>(_key(suffix)).onPressed, isNull);
    }
    expect(tester.widget<Text>(_key('shareReason')).data, isNotEmpty);
    expect(tester.widget<Text>(_key('qrReason')).data, isNotEmpty);
    expect(writes, isEmpty);
  });

  for (final role in TicketRole.values.where(
    (role) => role != TicketRole.organizer,
  )) {
    testWidgets('$role은 견본과 복사 기능에 접근할 수 없다', (tester) async {
      await _pump(tester, role: role);

      expect(_key('denied'), findsOneWidget);
      expect(_key('payload'), findsNothing);
      expect(_key('copy'), findsNothing);
      expect(writes, isEmpty);
    });
  }

  testWidgets('기본 역할은 접근을 거부한다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: TicketSharingPreview(onReturn: () {})),
      ),
    );

    expect(_key('denied'), findsOneWidget);
    expect(_key('copy'), findsNothing);
  });

  testWidgets('역할 변경 전에 보관한 복사 콜백도 현재 권한으로 거부한다', (tester) async {
    await _pump(tester);
    final copy = tester.widget<AppButton>(_key('copy')).onPressed!;
    await _pump(tester, role: TicketRole.member);

    copy();
    await tester.pumpAndSettle();

    expect(writes, isEmpty);
  });

  testWidgets('복사 처리 중 다시 눌러도 클립보드 쓰기는 한 번이다', (tester) async {
    final completion = Completer<void>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final arguments = call.arguments as Map<Object?, Object?>;
            writes.add(arguments['text']! as String);
            await completion.future;
          }
          return null;
        });
    await _pump(tester);
    final copy = tester.widget<AppButton>(_key('copy')).onPressed!;

    copy();
    copy();
    await tester.pump();
    expect(tester.widget<AppButton>(_key('copy')).onPressed, isNull);
    expect(writes, hasLength(1));
    completion.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<AppButton>(_key('copy')).onPressed, isNotNull);
  });

  testWidgets('클립보드 거부 후 오류를 표시하고 다시 복사할 수 있다', (tester) async {
    var attempts = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            attempts++;
            if (attempts == 1) {
              throw PlatformException(code: 'clipboard_denied');
            }
            final arguments = call.arguments as Map<Object?, Object?>;
            writes.add(arguments['text']! as String);
          }
          return null;
        });
    await _pump(tester);
    await tester.ensureVisible(_key('copy'));

    await tester.tap(_key('copy'));
    await tester.pumpAndSettle();

    expect(tester.widget<AppNotice>(_key('copyNotice')).message, isNotEmpty);
    expect(tester.widget<AppButton>(_key('copy')).onPressed, isNotNull);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(_key('copy'));
    await tester.tap(_key('copy'));
    await tester.pumpAndSettle();

    expect(writes, [tester.widget<Text>(_key('payload')).data]);
    expect(attempts, 2);
  });

  testWidgets('돌아가기를 누르면 통합 지점의 복귀 동작을 실행한다', (tester) async {
    var returns = 0;
    await _pump(tester, onReturn: () => returns++);
    await tester.ensureVisible(_key('return'));

    await tester.tap(_key('return'));

    expect(returns, 1);
  });
}
