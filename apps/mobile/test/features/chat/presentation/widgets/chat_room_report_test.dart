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
