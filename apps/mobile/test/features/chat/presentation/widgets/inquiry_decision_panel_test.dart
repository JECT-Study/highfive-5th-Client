import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';
import 'package:highfive/features/chat/presentation/widgets/inquiry_decision_panel.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/message/invitation_card.dart';
import 'package:highfive/shared/widgets/message/join_result_card.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    InquiryDecision decision = InquiryDecision.pending,
    bool canDecide = true,
    bool busy = false,
    ValueChanged<InquiryDecision>? onDecision,
    VoidCallback? onOpenConcert,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: InquiryDecisionPanel(
          decision: decision,
          applicantName: '오프비트',
          canDecide: canDecide,
          busy: busy,
          onDecision: onDecision ?? (_) {},
          onOpenConcert: onOpenConcert,
          onBrowseRecruitments: () {},
        ),
      ),
    ),
  );

  testWidgets('주최 대표자에게만 결정 컨트롤을 표시한다', (tester) async {
    await pump(tester, canDecide: false);
    expect(find.byType(InvitationCard), findsNothing);
    await pump(tester);
    expect(find.byType(InvitationCard), findsOneWidget);
  });

  testWidgets('초대 확인 전에는 결정하지 않으며 취소해도 유지한다', (tester) async {
    final decisions = <InquiryDecision>[];
    await pump(tester, onDecision: decisions.add);
    final card = tester.widget<InvitationCard>(find.byType(InvitationCard));
    card.onAccept!();
    await tester.pumpAndSettle();
    expect(decisions, isEmpty);
    await tester.tap(find.byKey(const ValueKey('inquiry_invitation_cancel')));
    await tester.pumpAndSettle();
    expect(decisions, isEmpty);
    card.onAccept!();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('inquiry_invitation_confirm')));
    await tester.pumpAndSettle();
    expect(decisions, [InquiryDecision.accepted]);
  });

  testWidgets('거절은 초대 시트 없이 거절 결정을 전달한다', (tester) async {
    final decisions = <InquiryDecision>[];
    await pump(tester, onDecision: decisions.add);
    tester.widget<InvitationCard>(find.byType(InvitationCard)).onDecline!();
    await tester.pump();
    expect(decisions, [InquiryDecision.rejected]);
    expect(
      find.byKey(const ValueKey('inquiry_invitation_confirm')),
      findsNothing,
    );
  });

  testWidgets('결정 중에는 두 컨트롤을 모두 막는다', (tester) async {
    await pump(tester, busy: true);
    final card = tester.widget<InvitationCard>(find.byType(InvitationCard));
    expect(card.onAccept, isNull);
    expect(card.onDecline, isNull);
  });

  testWidgets('확인 시트를 연 화면이 제거되면 이전 확인은 실행되지 않는다', (tester) async {
    final decisions = <InquiryDecision>[];
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: visible,
            builder: (context, shown, child) => shown
                ? InquiryDecisionPanel(
                    decision: InquiryDecision.pending,
                    applicantName: '오프비트',
                    canDecide: true,
                    onDecision: decisions.add,
                    onOpenConcert: null,
                    onBrowseRecruitments: () {},
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
    tester.widget<InvitationCard>(find.byType(InvitationCard)).onAccept!();
    await tester.pumpAndSettle();
    visible.value = false;
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('inquiry_invitation_confirm')));
    await tester.pumpAndSettle();
    expect(decisions, isEmpty);
  });

  testWidgets('수락한 카드의 바로가기가 연결된 행동을 실행한다', (tester) async {
    var opened = 0;
    await pump(
      tester,
      decision: InquiryDecision.accepted,
      onOpenConcert: () => opened++,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(JoinResultCard),
        matching: find.byType(AppButton),
      ),
    );
    expect(opened, 1);
    expect(find.byType(InvitationCard), findsNothing);
  });

  testWidgets('거절한 결과에는 공연 바로가기를 사용하지 않는다', (tester) async {
    var opened = 0;
    await pump(
      tester,
      decision: InquiryDecision.rejected,
      onOpenConcert: () => opened++,
    );
    await tester.tap(find.byType(AppButton));
    expect(opened, 0);
    expect(find.byKey(const ValueKey('inquiry_rejected')), findsOneWidget);
  });
}
