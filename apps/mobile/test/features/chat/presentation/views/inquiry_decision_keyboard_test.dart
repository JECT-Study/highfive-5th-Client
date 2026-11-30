import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/inquiry_chat_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/message/join_result_card.dart';

import '../chat_capture.dart';

void main() {
  setUpAll(loadChatCaptureFonts);
  for (final decision in [InquiryDecision.accepted, InquiryDecision.rejected]) {
    for (final width in [320.0, 375.0]) {
      for (final hasHistory in [false, true]) {
        testWidgets(
          '${decision.name} 뒤 폭 $width 이전 대화 $hasHistory 키보드에서도 최신 전송을 보여준다',
          (tester) async {
            tester.view.physicalSize = Size(width, 568);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final store = FakeChatStore(actors: ChatDemoFixture.actors);
            addTearDown(store.dispose);
            final applicant = store.bind(ChatDemoFixture.applicant.id);
            final host = store.bind(ChatDemoFixture.host.id);
            final room = await applicant.openInquiry(ChatDemoFixture.target);
            if (hasHistory) await applicant.send(room.id, '결정 전 문의');
            await host.decideInquiry(room.id, decision);
            await tester.pumpWidget(
              RepaintBoundary(
                key: const ValueKey('capture'),
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.light,
                  home: ProviderScope(
                    overrides: [chatRepositoryProvider.overrideWithValue(host)],
                    child: InquiryChatView(
                      roomId: room.id,
                      onBack: () {},
                      onBrowseRecruitments: () {},
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            tester.view.viewInsets = const FakeViewPadding(bottom: 300);
            addTearDown(tester.view.resetViewInsets);
            await tester.pumpAndSettle();
            await tester.enterText(find.byType(TextField), '결정 이후 새 메시지');
            await tester.pump();
            await tester.tap(find.byTooltip('보내기'));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            final viewport = tester.getRect(
              find.byKey(const ValueKey('chat_messages')),
            );
            final resolved = await tester.runAsync(
              () => host.watchRoom(room.id).first,
            );
            expect(resolved!.messages.last.text, '결정 이후 새 메시지');
            final latest = find.byKey(ValueKey(resolved.messages.last.id));
            expect(latest, findsOneWidget);
            final bubble = tester.getRect(latest);
            expect(bubble.top, greaterThanOrEqualTo(viewport.top));
            expect(bubble.bottom, lessThanOrEqualTo(viewport.bottom));
            await captureChatWidget(
              tester,
              'keyboard-after-${decision.name}-${width.toInt()}-$hasHistory',
            );
            final result = find.byType(JoinResultCard);
            await tester.scrollUntilVisible(
              result,
              50,
              scrollable: find.descendant(
                of: find.byKey(const ValueKey('chat_messages')),
                matching: find.byType(Scrollable),
              ),
              maxScrolls: 20,
            );
            await tester.pumpAndSettle();
            expect(result, findsOneWidget);
            expect(tester.getRect(result).overlaps(viewport), isTrue);
          },
        );
      }
    }
  }
}
