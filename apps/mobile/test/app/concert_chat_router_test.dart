import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/app.dart';
import 'package:highfive/app/chat_composition.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/models/chat_inbox_item.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/chat_list_view.dart';
import 'package:highfive/features/chat/presentation/views/concert_chat_room_view.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/shared/widgets/message/message_input_bar.dart';

import '../features/chat/presentation/chat_capture.dart';

class _Session extends SessionViewModel {
  @override
  Future<Session?> build() async => const Session(accessToken: 'fake-test');
}

void main() {
  setUpAll(loadChatCaptureFonts);

  testWidgets('수신함 공연방을 누르면 기존 경로로 열고 표시한 메시지만 읽는다', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('capture'),
        child: ProviderScope(
          overrides: [
            sessionConcertRepositoryProvider.overrideWith(
              (ref) => FakeConcertManagementRepository(
                FakeConcertRepository(),
                FakeConcertParticipantsRepository(),
              ),
            ),
            appEnvProvider.overrideWithValue(
              const AppEnv(
                flavor: Flavor.dev,
                chatFakeEnabled: true,
                apiBaseUrl: '',
                kakaoNativeAppKey: '',
                googleIosClientId: '',
                googleServerClientId: '',
              ),
            ),
            sessionProvider.overrideWith(_Session.new),
            sessionExpiryProvider.overrideWithValue(SessionExpiry()),
          ],
          child: const HighfiveApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    );
    final router = container.read(routerProvider);
    router.go(AppRoutes.chat);
    await tester.pumpAndSettle();
    final store = container.read(chatFakeStoreProvider)!;
    final applicant = store.bind(ChatDemoFixture.applicant.id);
    final host = store.bind(ChatDemoFixture.host.id);
    // 저장소 비동기 명령은 fake clock 밖에서 완료해야 위젯 pump가 멈추지 않는다.
    await tester.runAsync(() async {
      final inquiry = await applicant.openInquiry(ChatDemoFixture.target);
      await host.decideInquiry(inquiry.id, InquiryDecision.accepted);
    });
    await tester.pumpAndSettle();
    final chatScope = ProviderScope.containerOf(
      tester.element(find.byType(ChatListView)),
    );
    final room = chatScope
        .read(chatRoomsProvider(ChatInboxTab.all))
        .requireValue
        .singleWhere((room) => room.kind == ChatRoomKind.performance);
    await tester.runAsync(() => host.send(room.id, '읽음 경계 확인'));
    await tester.pumpAndSettle();
    expect(
      chatScope
          .read(chatRoomsProvider(ChatInboxTab.all))
          .requireValue
          .singleWhere((item) => item.id == room.id)
          .unreadCount,
      1,
    );
    await tester.tap(find.byKey(ValueKey('chat_inbox_room_${room.id}')));
    await tester.pumpAndSettle();
    expect(find.byType(ConcertChatRoomView), findsOneWidget);
    expect(find.byType(MessageInputBar), findsOneWidget);
    expect(
      GoRouterState.of(tester.element(find.byType(ConcertChatRoomView)))
          .pathParameters['roomId'],
      room.id,
    );
    final roomScope = ProviderScope.containerOf(
      tester.element(find.byType(ConcertChatRoomView)),
    );
    expect(
      roomScope.read(chatRoomProvider(room.id)).requireValue.unreadCount,
      0,
    );
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatListView), findsOneWidget);
    for (final concertId in ['A/B', 'A%2FB']) {
      final target = ChatDemoFixture.target;
      await tester.runAsync(() async {
        final inquiry = await applicant.openInquiry(
          InquiryTarget(
            postId: 'post-$concertId',
            concertId: concertId,
            title: concertId,
            details: const [],
            host: target.host,
            applicant: target.applicant,
          ),
        );
        await host.decideInquiry(inquiry.id, InquiryDecision.accepted);
      });
      await tester.pumpAndSettle();
    }
    for (final concertId in ['A/B', 'A%2FB']) {
      final scope = ProviderScope.containerOf(
        tester.element(find.byType(ChatListView)),
      );
      final selected = scope
          .read(chatRoomsProvider(ChatInboxTab.all))
          .requireValue
          .singleWhere(
            (room) =>
                room.kind == ChatRoomKind.performance && room.name == concertId,
          );
      final row = find.byKey(ValueKey('chat_inbox_room_${selected.id}'));
      await tester.scrollUntilVisible(
        row,
        80,
        scrollable: find.descendant(
          of: find.byKey(const PageStorageKey('chat_inbox_list')),
          matching: find.byType(Scrollable),
        ),
      );
      // 하단 고정 버튼에 가려지지 않도록 선택 행을 목록 상단으로 옮긴다.
      await Scrollable.ensureVisible(tester.element(row));
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(
        GoRouterState.of(tester.element(find.byType(ConcertChatRoomView)))
            .pathParameters['roomId'],
        selected.id,
      );
      await tester.enterText(find.byType(TextField), '보존할 초안 $concertId');
      await tester.pump();
      await tester.tap(find.byTooltip('참여자 보기'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ConcertChatRoomView>(find.byType(ConcertChatRoomView).last)
            .showParticipants,
        isTrue,
      );
      // 참여자 패널이 방을 덮는 동안 도착한 메시지는 읽지 않는다.
      final roomScope = ProviderScope.containerOf(
        tester.element(find.byType(ConcertChatRoomView).first),
      );
      int unread() => roomScope
          .read(chatRoomProvider(selected.id))
          .requireValue
          .unreadCount;
      await tester.runAsync(() => host.send(selected.id, '패널 뒤 $concertId'));
      await tester.pumpAndSettle();
      expect(unread(), 1);
      if (concertId == 'A/B') {
        await captureChatWidget(tester, 'concert-participants');
      }
      await tester.tap(find.byTooltip('참여자 닫기'));
      await tester.pumpAndSettle();
      expect(unread(), 0);
      // 참여자 목록을 닫으면 같은 방 화면으로 돌아와 초안을 유지한다.
      expect(find.text('보존할 초안 $concertId'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '');
      router.go(AppRoutes.chatMembersOf(selected.id));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ConcertChatRoomView>(find.byType(ConcertChatRoomView).last)
            .roomId,
        selected.id,
      );
      await tester.tap(find.byTooltip('참여자 닫기'));
      await tester.pumpAndSettle();
      // 직접 링크로 연 참여자 목록도 닫으면 같은 공연방으로 돌아온다.
      expect(
        tester
            .widget<ConcertChatRoomView>(find.byType(ConcertChatRoomView))
            .roomId,
        selected.id,
      );
      await tester.tap(find.byTooltip('뒤로'));
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
