import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/models/chat_report_reason.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/view_models/chat_moderation_view_model.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_room_report.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_status.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/message/report_item.dart';

class _Reports extends Fake implements ChatRepository {
  final reports = <(String, ChatReportReason, String?)>[];
  ChatException? failure;

  @override
  int get roleRevision => 0;

  @override
  Future<void> report(
    String roomId,
    ChatReportReason reason, {
    String? detail,
  }) async {
    reports.add((roomId, reason, detail));
    if (failure case final error?) throw error;
  }
}

/// 방 화면처럼 신고 ViewModel을 구독한 채로 신고 시트를 연다.
class _Host extends ConsumerWidget {
  const _Host({required this.isCurrent});

  final bool Function() isCurrent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(chatModerationProvider('42'));
    return Scaffold(
      body: TextButton(
        key: const ValueKey('test_open_report'),
        onPressed: () => reportChatRoom(
          context,
          ref,
          roomId: '42',
          isCurrentRoom: isCurrent,
        ),
        child: const SizedBox.square(dimension: 44),
      ),
    );
  }
}

void main() {
  final submit = find.byKey(const ValueKey('chat_report_submit'));
  Finder reason(ChatReportReason value) =>
      find.byKey(ValueKey('chat_report_reason_${value.name}'));

  Future<void> open(
    WidgetTester tester,
    _Reports repository, {
    bool Function()? isCurrent,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [chatRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          theme: AppTheme.concertDark,
          home: _Host(isCurrent: isCurrent ?? () => true),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('test_open_report')));
    await tester.pumpAndSettle();
  }

  AppButton button(WidgetTester tester) => tester.widget<AppButton>(submit);

  testWidgets('기타 사유의 길이 표시와 제출 제한이 공백과 이모지를 같은 기준으로 센다', (tester) async {
    final repository = _Reports();
    await open(tester, repository);
    await tester.tap(reason(ChatReportReason.etc));
    await tester.pump();
    final controller = tester
        .widget<TextField>(find.byType(TextField))
        .controller!;
    final detail = '  ${'😀' * 51}  ';
    await tester.enterText(find.byType(TextField), detail);
    await tester.pump();

    expect(button(tester).onPressed, isNull);
    final over = find.text(
      '${detail.trim().length}/${ChatReportReason.detailMaxLength}',
    );
    expect(over, findsOneWidget);
    expect(tester.getSemantics(over), isSemantics(isLiveRegion: true));
    expect(find.byType(AppNotice), findsNothing);
    expect(controller.text, detail);
    expect(repository.reports, isEmpty);

    final valid = '😀' * 50;
    await tester.enterText(find.byType(TextField), valid);
    await tester.pump();
    expect(over, findsNothing);
    expect(
      find.text('${valid.length}/${ChatReportReason.detailMaxLength}'),
      findsOneWidget,
    );
    expect(button(tester).onPressed, isNotNull);
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.reports, [('42', ChatReportReason.etc, valid)]);
  });

  for (final length in [100, 101]) {
    testWidgets('컨트롤러의 한글 $length 자는 길이 경계에 맞게 제출한다', (tester) async {
      final repository = _Reports();
      await open(tester, repository);
      await tester.tap(reason(ChatReportReason.etc));
      await tester.pump();
      final controller = tester
          .widget<TextField>(find.byType(TextField))
          .controller!;
      final detail = '가' * length;
      controller.value = TextEditingValue(
        text: detail,
        selection: TextSelection.collapsed(offset: detail.length),
        composing: TextRange(start: detail.length - 1, end: detail.length),
      );
      await tester.pump();

      if (length == 100) {
        expect(button(tester).onPressed, isNotNull);
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(repository.reports, [('42', ChatReportReason.etc, detail)]);
      } else {
        expect(button(tester).onPressed, isNull);
        expect(repository.reports, isEmpty);
        expect(controller.text, detail);
      }
    });
  }

  testWidgets('사유를 하나 고른 뒤에만 제출하고, 접수되면 안내한다', (tester) async {
    final repository = _Reports();
    await open(tester, repository);

    expect(
      find.byType(ReportItem),
      findsNWidgets(ChatReportReason.values.length),
    );
    expect(button(tester).onPressed, isNull);

    await tester.tap(reason(ChatReportReason.abuseHarassment));
    await tester.pump();
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(repository.reports, [
      ('42', ChatReportReason.abuseHarassment, null),
    ]);
    expect(find.byType(ReportItem), findsNothing);
    // 서버 명세의 접수 안내 문구다.
    expect(find.text('신고가 접수됐어요.'), findsOneWidget);
  });

  testWidgets('좁은 화면에서 긴 신고 사유의 커서가 키보드 위에 있고 제출까지 스크롤된다', (tester) async {
    final repository = _Reports();
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(404, 568)
      ..padding = const FakeViewPadding(top: 24, right: 84, bottom: 34)
      ..viewPadding = const FakeViewPadding(top: 24, right: 84, bottom: 34);
    addTearDown(tester.view.reset);
    await open(tester, repository);
    final other = reason(ChatReportReason.etc);
    await tester.ensureVisible(other);
    await tester.tap(other);
    await tester.pumpAndSettle();
    final input = find.byType(TextField);
    await tester.ensureVisible(input);
    await tester.showKeyboard(input);
    tester.view
      ..padding = const FakeViewPadding(top: 24, right: 84)
      ..viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    final detail = List.filled(7, '신고 사유를 작성합니다.').join('\n');
    await tester.enterText(input, detail);
    await tester.pumpAndSettle();
    final state = tester.state<EditableTextState>(find.byType(EditableText));
    final render = state.renderEditable;
    final cursor = render
        .getLocalRectForCaret(state.textEditingValue.selection.extent)
        .shift(render.localToGlobal(Offset.zero));
    expect(cursor.top, greaterThanOrEqualTo(24));
    expect(cursor.bottom, lessThanOrEqualTo(568 - 300));
    expect(cursor.right, lessThanOrEqualTo(404 - 84));
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    expect(tester.getRect(submit).bottom, lessThanOrEqualTo(568 - 300));
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.reports, [('42', ChatReportReason.etc, detail)]);
  });

  testWidgets('기타는 내용을 적어야 제출하고 앞뒤 공백을 뺀 내용을 보낸다', (tester) async {
    final repository = _Reports();
    await open(tester, repository);

    await tester.tap(reason(ChatReportReason.etc));
    await tester.pump();
    expect(button(tester).onPressed, isNull);

    await tester.enterText(find.byType(TextField), '  계좌이체 요구  ');
    await tester.pump();
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(repository.reports, [('42', ChatReportReason.etc, '계좌이체 요구')]);
  });

  testWidgets('신고가 거절되면 원인에 맞는 안내를 띄운다', (tester) async {
    const failure = ChatException(ChatFailure.offline);
    final repository = _Reports()..failure = failure;
    await open(tester, repository);

    await tester.tap(reason(ChatReportReason.spamAd));
    await tester.pump();
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.text(chatFailureMessage(failure)), findsOneWidget);
  });

  testWidgets('시트를 여는 동안 다른 방으로 바뀌면 신고하지 않는다', (tester) async {
    final repository = _Reports();
    var current = true;
    await open(tester, repository, isCurrent: () => current);

    await tester.tap(reason(ChatReportReason.impersonation));
    await tester.pump();
    current = false;
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(repository.reports, isEmpty);
  });
}
