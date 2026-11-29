import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/sdk/share_sheet.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/widgets/band_profile_header.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_toast.dart';

const _myBand = BandProfile(
  bandId: 4,
  name: '롹롹',
  isMyBand: true,
  inviteCode: 'A7K2',
);

/// 공유 시트 대신 넘긴 글을 기록한다.
class _FakeShareSheet extends ShareSheet {
  final shared = <String>[];

  @override
  Future<void> shareText(String text, {Rect? origin}) async => shared.add(text);
}

/// 클립보드 호출을 [onCopy]로 받는다. 테스트가 끝나면 되돌린다.
void _mockClipboard(
  WidgetTester tester,
  Future<Object?> Function(Object?) onCopy,
) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async =>
        call.method == 'Clipboard.setData' ? onCopy(call.arguments) : null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
}

Future<void> _pump(
  WidgetTester tester,
  BandProfile profile, [
  ShareSheet? share,
]) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bandProfileShareSheetProvider.overrideWithValue(
          share ?? _FakeShareSheet(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: BandProfileHeader(profile: profile)),
      ),
    ),
  );
}

/// 토스트의 타이머가 끝나 닫힐 때까지 넘긴다 (테스트가 끝날 때 남은 타이머가 없게).
Future<void> _closeToast(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 4));

void main() {
  testWidgets('코드 복사하기를 누르면 방 코드를 복사하고 코드가 든 토스트를 띄운다', (tester) async {
    final copied = <Object?>[];
    _mockClipboard(tester, (arguments) async => copied.add(arguments));
    await _pump(tester, _myBand);

    await tester.tap(find.byKey(BandProfileHeader.copyButtonKey));
    await tester.pump();

    expect(copied, [
      {'text': 'A7K2'},
    ]);
    expect(
      tester.widget<AppToast>(find.byType(AppToast)).message,
      contains('A7K2'),
    );
    await _closeToast(tester);
  });

  testWidgets('복사에 실패하면 코드 대신 다시 시도 안내 토스트를 띄운다', (tester) async {
    _mockClipboard(
      tester,
      (_) async => throw PlatformException(code: 'clipboard'),
    );
    await _pump(tester, _myBand);

    await tester.tap(find.byKey(BandProfileHeader.copyButtonKey));
    await tester.pump();

    final toast = tester.widget<AppToast>(find.byType(AppToast));
    expect(toast.message, isNot(contains('A7K2')));
    await _closeToast(tester);
  });

  testWidgets('공유 아이콘을 누르면 방 코드가 든 글을 공유 시트에 넘긴다', (tester) async {
    final share = _FakeShareSheet();
    await _pump(tester, _myBand, share);

    await tester.tap(find.byKey(BandProfileHeader.shareButtonKey));
    await tester.pump();

    expect(share.shared, hasLength(1));
    expect(share.shared.single, contains('A7K2'));
  });

  testWidgets('코드가 없으면 복사·공유 버튼이 꺼진다', (tester) async {
    await _pump(tester, _myBand.copyWith(inviteCode: null));

    final copy = tester.widget<AppButton>(
      find.byKey(BandProfileHeader.copyButtonKey),
    );
    final share = tester.widget<IconButton>(
      find.descendant(
        of: find.byKey(BandProfileHeader.shareButtonKey),
        matching: find.byType(IconButton),
      ),
    );
    expect(copy.onPressed, isNull);
    expect(share.onPressed, isNull);
  });

  testWidgets('다른 팀이면 복사·공유 버튼이 없다', (tester) async {
    await _pump(tester, _myBand.copyWith(isMyBand: false, inviteCode: null));

    expect(find.byKey(BandProfileHeader.copyButtonKey), findsNothing);
    expect(find.byKey(BandProfileHeader.shareButtonKey), findsNothing);
  });
}
