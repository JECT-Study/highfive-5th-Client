import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/chat/data/repositories/remote_chat_repository.dart';
import 'package:highfive/features/chat/data/services/chat_service.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/inquiry_chat_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/message/chat_top_bar.dart';
import 'package:highfive/shared/widgets/message/invitation_card.dart';
import 'package:highfive/shared/widgets/message/join_result_card.dart';
import 'package:highfive/shared/widgets/message/message_input_bar.dart';
import 'package:highfive/shared/widgets/message/post_link_bar.dart';

import '../../data/chat_api_stub.dart';

void main() {
  for (final received in [true, false]) {
    testWidgets('밴드 프로필의 ${received ? '받은' : '보낸'} 문의방에서 공고 없이 읽고 대화한다', (
      tester,
    ) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final myBandId = received ? 3 : 2;
      const path = '/api/v1/chat-rooms/3';
      const read = 'PATCH $path/read';
      const send = 'POST $path/messages';
      const message = '다음 공연은 언제인가요?';
      final api = ChatApiStub()
        ..reply('GET $path', {
          // 받은 문의는 응답의 권한 플래그가 어긋나도 공고 없는 방임을 우선한다.
          ...chatDetailJson(myBandIds: [myBandId], canAnswer: received),
          'inquiryStatus': null,
          'recruitPostId': null,
          'concertId': null,
          'concertTitle': null,
          'myLastReadMessageId': 9,
        })
        ..reply('GET $path/messages', chatPageJson([10]))
        ..reply(read, null)
        ..reply(
          send,
          chatMessageJson(11, bandId: myBandId, content: message),
          status: 201,
        );
      final repository = RemoteChatRepository(
        service: ChatService(chatTestDio(api)),
        myBands: chatTestMemberships(api),
        socket: FakeChatSocket(),
        readAccessToken: () async => 'test-token',
        expiry: SessionExpiry(),
      );
      addTearDown(repository.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [chatRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: InquiryChatView(
              roomId: '3',
              onBack: () {},
              onViewPost: (_) => fail('프로필 문의에는 공고가 없습니다.'),
              onOpenConcert: (_) => fail('프로필 문의에는 합류할 공연이 없습니다.'),
              onBrowseRecruitments: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bar = tester.widget<ChatTopBar>(find.byType(ChatTopBar));
      expect(bar.title, received ? '소음공장' : '오프비트');
      expect(find.byType(PostLinkBar), findsNothing);
      expect(find.byType(InvitationCard), findsNothing);
      expect(find.byType(JoinResultCard), findsNothing);
      expect(await repository.membershipGrant('3'), isNull);
      expect(api.requestsTo(read).map((r) => r.data), [
        {'lastReadMessageId': 10},
      ]);

      await expectLater(
        repository.decideInquiry('3', InquiryDecision.accepted),
        throwsA(isA<ChatException>()),
      );
      expect(api.requestsTo('POST $path/accept'), isEmpty);

      await tester.enterText(find.byType(TextField), message);
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.byType(MessageInputBar),
          matching: find.byType(AppIconButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(api.requestsTo(send).single.data, {'content': message});
      expect(find.byKey(const ValueKey('11')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
