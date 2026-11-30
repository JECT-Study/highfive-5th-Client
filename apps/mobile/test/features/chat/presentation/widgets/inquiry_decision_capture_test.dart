import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';
import 'package:highfive/features/chat/presentation/widgets/inquiry_decision_panel.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_bottom_sheet.dart';
import 'package:highfive/shared/widgets/message/invitation_card.dart';

import '../chat_capture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadChatCaptureFonts);

  for (final width in [320.0, 375.0]) {
    for (final decision in InquiryDecision.values) {
      testWidgets('${decision.name} 카드가 폭 $width 안에 배치된다', (tester) async {
        tester.view.physicalSize = Size(width, 812);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('capture'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              home: Scaffold(
                body: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.x5),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InquiryDecisionPanel(
                            decision: decision,
                            applicantName: '오프비트',
                            canDecide: true,
                            onDecision: (_) {},
                            onOpenConcert: () {},
                            onBrowseRecruitments: () {},
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await captureChatWidget(tester, '${decision.name}-${width.toInt()}');

        if (decision == InquiryDecision.pending) {
          tester
              .widget<InvitationCard>(find.byType(InvitationCard))
              .onAccept!();
          await tester.pumpAndSettle();
          expect(find.byType(AppBottomSheet), findsOneWidget);
          expect(tester.takeException(), isNull);
          await captureChatWidget(tester, 'confirmation-${width.toInt()}');
        }
      });
    }
  }
}
