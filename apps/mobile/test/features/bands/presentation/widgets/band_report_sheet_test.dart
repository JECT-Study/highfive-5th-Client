import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/presentation/widgets/band_report_sheet.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/app_list_row.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/message/report_item.dart';

final _more = find.byType(BandReportMenuButton);
final _menu = find.byType(BandReportMenuSheet);
final _sheet = find.byType(BandReportSheet);
final _field = find.descendant(of: _sheet, matching: find.byType(EditableText));
final _submit = find.byKey(BandReportSheet.submitKey);
final _notice = find.descendant(of: _sheet, matching: find.byType(AppNotice));

/// 신고 대상인 프로필 화면처럼 상단 바에 ⋮를 둔다. [shown]이 false가 되면
/// 프로필을 다시 읽거나 내 밴드가 된 것처럼 버튼이 빠진다.
class _Page extends StatelessWidget {
  const _Page({required this.shown});

  final ValueNotifier<bool> shown;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: shown,
    builder: (context, visible, _) => Scaffold(
      appBar: AppTopBar(
        title: '밴드 프로필',
        trailing: visible ? const BandReportMenuButton() : null,
      ),
      body: const SizedBox.expand(),
    ),
  );
}

/// 빈 첫 화면 위에 [_Page]를 쌓는다. 시트를 두 번 닫으려 하면 이 화면이 닫혀 드러난다.
Future<ValueNotifier<bool>> _pump(
  WidgetTester tester, {
  double textScale = 1,
}) async {
  final shown = ValueNotifier(true);
  addTearDown(shown.dispose);
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: navigator,
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const SizedBox.shrink(),
    ),
  );
  navigator.currentState!.push(
    MaterialPageRoute<void>(builder: (_) => _Page(shown: shown)),
  );
  await tester.pumpAndSettle();
  return shown;
}

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(_more);
  await tester.pumpAndSettle();
  expect(_menu, findsOneWidget);
}

Future<void> _openSheet(WidgetTester tester) async {
  await _openMenu(tester);
  await tester.tap(find.byKey(BandReportMenuSheet.reportKey));
  await tester.pumpAndSettle();
  expect(_menu, findsNothing);
  expect(_sheet, findsOneWidget);
}

Future<void> _choose(WidgetTester tester, BandReportReason reason) async {
  final row = find.byKey(BandReportSheet.reasonKey(reason));
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.ensureVisible(_field);
  await tester.enterText(_field, text);
  await tester.pump();
}

String _detail(WidgetTester tester) =>
    tester.widget<EditableText>(_field).controller.text;

bool _canSubmit(WidgetTester tester) =>
    tester.widget<AppButton>(_submit).onPressed != null;

void main() {
  group('BandReportSheet.canSubmit', () {
    test('사유를 골라야 하고, 기타만 공백을 뺀 내용이 있어야 한다', () {
      expect(BandReportSheet.canSubmit(null, '내용'), isFalse);
      for (final reason in BandReportReason.values) {
        final required = reason == BandReportReason.etc;
        expect(BandReportSheet.canSubmit(reason, ''), !required);
        expect(BandReportSheet.canSubmit(reason, ' \n\u3000'), !required);
        expect(BandReportSheet.canSubmit(reason, ' 사유 '), isTrue);
      }
    });

    test('기타는 폭 없는 공백·한글 채움 문자처럼 보이지 않는 글자만 있으면 내용이 없다', () {
      for (final invisible in [
        '\u200B',
        '\u3164',
        '\u200B\u200C\u200D\u2060\uFEFF\u00AD\u115F\u1160\uFFA0',
        ' \u200B\n\u3000',
      ]) {
        expect(
          BandReportSheet.canSubmit(BandReportReason.etc, invisible),
          isFalse,
          reason: invisible.runes.map((r) => r.toRadixString(16)).join(' '),
        );
        expect(
          BandReportSheet.canSubmit(BandReportReason.abuse, invisible),
          isTrue,
        );
      }
      expect(
        BandReportSheet.canSubmit(BandReportReason.etc, '\u200B가'),
        isTrue,
      );
      expect(BandReportSheet.canSubmit(BandReportReason.etc, '👍🏽'), isTrue);
    });

    test('길이는 UTF-16이 아니라 문자 단위로 200자까지다', () {
      const max = BandReportSheet.detailMaxLength;
      final emoji = '👍🏽' * max;
      expect(emoji.length, greaterThan(max));
      expect(BandReportSheet.canSubmit(BandReportReason.etc, emoji), isTrue);
      expect(
        BandReportSheet.canSubmit(BandReportReason.etc, '$emoji가'),
        isFalse,
      );
      expect(
        BandReportSheet.canSubmit(BandReportReason.abuse, '가' * max),
        isTrue,
      );
    });
  });

  testWidgets('⋮ → 신고하기 → 사유 5개 중 하나만 고르고, 고른 줄 아래에만 입력칸이 열린다', (tester) async {
    await _pump(tester);
    await _openSheet(tester);

    expect(BandReportReason.values, hasLength(5));
    expect(
      find.descendant(of: _sheet, matching: find.byType(ReportItem)),
      findsNWidgets(BandReportReason.values.length),
    );
    expect(_field, findsNothing);
    expect(_canSubmit(tester), isFalse);

    for (final reason in BandReportReason.values) {
      await _choose(tester, reason);
      for (final other in BandReportReason.values) {
        expect(
          tester
              .widget<ReportItem>(find.byKey(BandReportSheet.reasonKey(other)))
              .selected,
          other == reason,
          reason: '$reason 선택 중 $other',
        );
      }
      expect(_field, findsOneWidget, reason: '$reason');
      expect(
        find.descendant(
          of: find.byKey(BandReportSheet.reasonKey(reason)),
          matching: find.byType(EditableText),
        ),
        findsOneWidget,
        reason: '$reason',
      );
      expect(
        _canSubmit(tester),
        reason != BandReportReason.etc,
        reason: '$reason 빈 내용',
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('기타는 공백만 적으면 제출할 수 없고, 사유를 바꿔도 적은 내용은 따라간다', (tester) async {
    await _pump(tester);
    await _openSheet(tester);

    await _choose(tester, BandReportReason.etc);
    await _type(tester, '   ');
    expect(_canSubmit(tester), isFalse);
    await _type(tester, '\u200B\u3164');
    expect(_canSubmit(tester), isFalse);
    await _type(tester, ' 사유 ');
    expect(_canSubmit(tester), isTrue);
    await _type(tester, '');
    expect(_canSubmit(tester), isFalse);

    await _choose(tester, BandReportReason.threat);
    expect(_canSubmit(tester), isTrue);
    await _type(tester, '위협 메시지');
    await _choose(tester, BandReportReason.etc);
    expect(_detail(tester), '위협 메시지');
    expect(_canSubmit(tester), isTrue);
  });

  testWidgets('자세한 사유는 문자 단위 200자에서 더 들어가지 않는다', (tester) async {
    await _pump(tester);
    await _openSheet(tester);
    await _choose(tester, BandReportReason.abuse);
    const max = BandReportSheet.detailMaxLength;

    await _type(tester, 'a' * (max + 1));
    expect(_detail(tester), 'a' * max);

    // 한도에 닿은 칸은 더 넣어도 그대로라(Flutter 기본 동작) 비운 뒤 넣는다.
    await _type(tester, '');
    await _type(tester, '👍🏽' * (max + 1));
    expect(_detail(tester).characters.length, max);
    expect(_detail(tester), '👍🏽' * max);
    expect(_canSubmit(tester), isTrue);
  });

  testWidgets('제출 전부터 준비 중 안내가 있고, 제출을 눌러도 보내거나 닫지 않고 입력을 남긴다', (tester) async {
    await _pump(tester);
    await _openSheet(tester);

    expect(_notice, findsOneWidget);
    expect(tester.widget<AppNotice>(_notice).type, AppNoticeType.info);

    await _choose(tester, BandReportReason.etc);
    await _type(tester, '구체적인 사유');
    expect(tester.widget<EditableText>(_field).focusNode.hasFocus, isTrue);
    await tester.ensureVisible(_submit);
    await tester.pumpAndSettle();
    await tester.tap(_submit);
    await tester.tap(_submit);
    await tester.pumpAndSettle();

    expect(_sheet, findsOneWidget);
    expect(find.byType(_Page), findsOneWidget);
    expect(_detail(tester), '구체적인 사유');
    expect(
      tester
          .widget<ReportItem>(
            find.byKey(BandReportSheet.reasonKey(BandReportReason.etc)),
          )
          .selected,
      isTrue,
    );
    expect(tester.widget<AppNotice>(_notice).type, AppNoticeType.warning);
    expect(tester.widget<EditableText>(_field).focusNode.hasFocus, isFalse);
    expect(find.byType(AppDialog), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('닫기·뒤로 가기는 아무것도 남기지 않고 닫히며 다시 열면 빈 칸이다', (tester) async {
    await _pump(tester);

    await _openMenu(tester);
    await tester.tap(find.byKey(BandReportMenuSheet.closeKey));
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(_sheet, findsNothing);
    expect(find.byType(_Page), findsOneWidget);

    await _openSheet(tester);
    await _choose(tester, BandReportReason.etc);
    await _type(tester, '닫으면 사라질 내용');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(find.byType(_Page), findsOneWidget);

    await _openSheet(tester);
    await _choose(tester, BandReportReason.etc);
    expect(_detail(tester), isEmpty);
    expect(_canSubmit(tester), isFalse);
  });

  testWidgets('⋮·신고하기·닫기가 한 프레임에 두 번 실행돼도 시트는 하나이고 화면은 닫히지 않는다', (
    tester,
  ) async {
    await _pump(tester);
    // 같은 프레임의 두 번째 포인터는 Navigator가 흡수한다. 접근성 동작·키보드처럼
    // 콜백이 곧바로 두 번 불리는 경우를 본다.
    void twice(VoidCallback? action) {
      action!();
      action();
    }

    twice(
      tester
          .widget<IconButton>(
            find.descendant(of: _more, matching: find.byType(IconButton)),
          )
          .onPressed,
    );
    await tester.pumpAndSettle();
    expect(_menu, findsOneWidget);

    twice(
      tester
          .widget<AppListRow>(find.byKey(BandReportMenuSheet.reportKey))
          .onTap,
    );
    await tester.pumpAndSettle();
    expect(_sheet, findsOneWidget);
    expect(find.byType(_Page), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);

    await _openMenu(tester);
    twice(
      tester
          .widget<AppButton>(find.byKey(BandReportMenuSheet.closeKey))
          .onPressed,
    );
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(find.byType(_Page), findsOneWidget);
    expect(_more, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('⋮가 빠지면 열린 신고 시트와 입력을 버리고, 다시 열면 빈 칸이다', (tester) async {
    final shown = await _pump(tester);
    await _openSheet(tester);
    await _choose(tester, BandReportReason.etc);
    await _type(tester, '버려야 할 내용');

    shown.value = false;
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(_more, findsNothing);
    expect(find.byType(_Page), findsOneWidget);

    shown.value = true;
    await tester.pumpAndSettle();
    await _openSheet(tester);
    await _choose(tester, BandReportReason.etc);
    expect(_detail(tester), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('메뉴를 연 채 ⋮가 빠지면 메뉴를 닫고, 신고하기를 누른 프레임에 빠져도 신고 시트를 열지 않는다', (
    tester,
  ) async {
    final shown = await _pump(tester);
    await _openMenu(tester);
    shown.value = false;
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(_sheet, findsNothing);

    shown.value = true;
    await tester.pumpAndSettle();
    await _openMenu(tester);
    await tester.tap(find.byKey(BandReportMenuSheet.reportKey));
    shown.value = false;
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(_sheet, findsNothing);
    expect(find.byType(_Page), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('좁은 화면·큰 글자에서도 사유를 말줄임 없이 보이고, 화면 읽기에는 전체 사유와 선택을 알린다', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(tester, textScale: 2);
    await _openSheet(tester);
    await _choose(tester, BandReportReason.transferOrLink);

    for (final reason in BandReportReason.values) {
      final label = find.descendant(
        of: find.byKey(BandReportSheet.reasonKey(reason)),
        matching: find.text(reason.label),
      );
      expect(
        tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
        isFalse,
        reason: reason.name,
      );
    }
    expect(
      tester.getSemantics(
        find.bySemanticsLabel(BandReportReason.transferOrLink.label),
      ),
      isSemantics(
        label: BandReportReason.transferOrLink.label,
        isButton: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('좁은 화면·큰 글자·키보드에서도 넘치지 않고 제출에 닿는다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(tester, textScale: 2);
    await _openSheet(tester);
    await _choose(tester, BandReportReason.transferOrLink);
    await _choose(tester, BandReportReason.etc);

    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await _type(tester, '키보드가 열린 상태');
    await tester.pumpAndSettle();
    await tester.ensureVisible(_submit);
    await tester.pumpAndSettle();
    await tester.tap(_submit);
    await tester.pumpAndSettle();

    expect(tester.widget<AppNotice>(_notice).type, AppNoticeType.warning);
    expect(_detail(tester), '키보드가 열린 상태');
    expect(tester.takeException(), isNull);
  });
}
