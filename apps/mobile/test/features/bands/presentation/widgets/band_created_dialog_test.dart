import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/sdk/share_sheet.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/widgets/band_created_dialog.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';

const _band = (id: 12, name: '소음공장', inviteCode: 'A7K2');

/// 공유 시트 대신 넘긴 글을 기록한다.
class _FakeShareSheet extends ShareSheet {
  final shared = <String>[];

  @override
  Future<void> shareText(String text, {Rect? origin}) async => shared.add(text);
}

/// 버튼을 누르면 팝업을 띄우는 화면. 닫힌 횟수를 돌려받는다.
Future<List<String>> _pump(WidgetTester tester, _FakeShareSheet share) async {
  final closed = <String>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        shareSheetProvider.overrideWithValue(share),
        bandInviteUriProvider.overrideWithValue(
          (code) => Uri.https('example.test', '/invite/$code'),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              await showBandCreatedDialog(context, band: _band);
              closed.add('closed');
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return closed;
}

void main() {
  testWidgets('작은 화면에서 방 코드 팝업의 마지막 버튼이 3버튼 탐색 위에 보인다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 568)
      ..viewPadding = const FakeViewPadding(top: 24, bottom: 48)
      ..padding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.reset);
    final closed = await _pump(tester, _FakeShareSheet());
    final next = find.byType(AppButton).last;
    await tester.ensureVisible(next);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(next).dy, lessThanOrEqualTo(568 - 48));
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(closed, hasLength(1));
  });

  testWidgets('생성 결과에는 밴드 이름과 방 코드가 보이고 팀원 수는 없다', (tester) async {
    await _pump(tester, _FakeShareSheet());

    expect(find.textContaining(_band.name), findsOneWidget);
    expect(find.text(_band.inviteCode), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d+\s*명')), findsNothing);
  });

  testWidgets('코드복사를 누르면 방 코드를 클립보드에 넣고 복사했다고 알린다', (tester) async {
    final copied = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') copied.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _pump(tester, _FakeShareSheet());

    await tester.tap(find.text('코드복사'));
    await tester.pump();

    expect(copied, [
      {'text': 'A7K2'},
    ]);
    expect(find.text('복사했어요'), findsOneWidget);
  });

  testWidgets('공유하기를 누르면 방 코드가 든 글을 공유 시트에 넘긴다', (tester) async {
    final share = _FakeShareSheet();
    await _pump(tester, share);

    await tester.tap(find.text('공유하기'));
    await tester.pump();

    expect(share.shared, hasLength(1));
    expect(share.shared.single, contains('https://example.test/invite/A7K2'));
    expect('A7K2'.allMatches(share.shared.single), hasLength(2));
  });

  testWidgets('바깥을 눌러도 닫히지 않고, 다음을 누르면 닫힌다', (tester) async {
    final closed = await _pump(tester, _FakeShareSheet());

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('A7K2'), findsOneWidget);

    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();

    expect(find.text('A7K2'), findsNothing);
    expect(closed, ['closed']);
  });
}
