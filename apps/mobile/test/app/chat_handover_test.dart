import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/chat_composition.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/concert_chat_room_view.dart';
import 'package:highfive/features/chat/presentation/views/inquiry_chat_view.dart';
import 'package:highfive/features/chat/presentation/view_models/chat_command_view_model.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/message/invitation_card.dart';
import 'package:highfive/shared/widgets/message/message_bubble.dart';
import 'package:highfive/shared/widgets/message/message_input_bar.dart';
import 'package:highfive/shared/widgets/message/system_message.dart';

import '../features/chat/presentation/chat_capture.dart';

class _Session extends SessionViewModel {
  @override
  Future<Session?> build() async => const Session(accessToken: 'fake-session');

  void replace(Session? session) => state = AsyncData(session);
}

AppEnv _env(Flavor flavor, bool enabled) => AppEnv(
  flavor: flavor,
  chatFakeEnabled: enabled,
  apiBaseUrl: '',
  kakaoNativeAppKey: '',
  googleIosClientId: '',
  googleServerClientId: '',
);

ProviderContainer _container([
  Flavor flavor = Flavor.dev,
  bool enabled = true,
]) => ProviderContainer(
  overrides: [
    appEnvProvider.overrideWithValue(_env(flavor, enabled)),
    sessionProvider.overrideWith(_Session.new),
    sessionExpiryProvider.overrideWithValue(SessionExpiry()),
    // fake를 켜지 않은 조합은 실서버 저장소를 만든다. 네트워크 없는 저장소로 바꿔 끼운다.
    chatRepositoryFactoryProvider.overrideWithValue(
      () =>
          FakeChatStore(actors: ChatDemoFixture.actors)
              .bind(ChatDemoFixture.applicant.id),
    ),
  ],
);

Future<ProviderContainer> _readyContainer(
  WidgetTester tester, [
  Flavor flavor = Flavor.dev,
  bool enabled = true,
]) async => (await tester.runAsync(() async {
  final container = _container(flavor, enabled);
  await container.read(sessionProvider.future);
  return container;
}))!;

void main() {
  setUpAll(loadChatCaptureFonts);

  for (final kind in ChatRoomKind.values) {
    for (final width in [320.0, 375.0]) {
      for (final dark in [false, true]) {
        testWidgets('$kind $width dark=$dark 열린 방에서 fake 위임 후 전임 차단과 신임 전송', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 812);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final container = await _readyContainer(tester);
          addTearDown(container.dispose);
          final (store, room, before) = (await tester.runAsync(() async {
            final store = container.read(chatFakeStoreProvider)!;
            final old = container.read(chatDemoRepositoryProvider)!;
            final inquiry = await old.openInquiry(ChatDemoFixture.target);
            if (kind == ChatRoomKind.performance) {
              await store
                  .bind(ChatDemoFixture.host.id)
                  .decideInquiry(inquiry.id, InquiryDecision.accepted);
            }
            final room = (await old.rooms().first).singleWhere(
              (room) => room.kind == kind,
            );
            await old.send(room.id, '위임 전에 작성한 대화입니다.');
            final before = (await old.watchRoom(room.id).first).messages.last;
            return (store, room, before);
          }))!;
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: RepaintBoundary(
                key: const ValueKey('capture'),
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.light,
                  themeMode: dark ? ThemeMode.dark : ThemeMode.light,
                  home: ChatComposition(
                    builder: (context, controls, _) =>
                        kind == ChatRoomKind.inquiry
                        ? InquiryChatView(
                            roomId: room.id,
                            onBack: () {},
                            onBrowseRecruitments: () {},
                            demoControls: controls,
                          )
                        : ConcertChatRoomView(
                            roomId: room.id,
                            onBack: () {},
                            demoControls: controls,
                            onMembers: () => Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (context) => ChatComposition(
                                  builder: (context, controls, target) =>
                                      ConcertChatRoomView(
                                        roomId: room.id,
                                        showParticipants: true,
                                        onBack: () =>
                                            Navigator.of(context).pop(),
                                      ),
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final prefix =
              '${kind.name}-${width.toInt()}-${dark ? 'dark' : 'light'}';
          await captureChatWidget(tester, '$prefix-before');
          await tester.enterText(find.byType(TextField), 'stale draft');
          await tester.pump();
          final staleInput = tester.widget<MessageInputBar>(
            find.byType(MessageInputBar),
          );
          final local = ProviderScope.containerOf(
            tester.element(find.byType(MessageInputBar)),
          );
          final staleSend = staleInput.onSend!;
          final staleEvent = tester
              .widget<TextButton>(
                find.byKey(
                  ValueKey('chat_fake_handover_${ChatDemoFixture.member.id}'),
                ),
              )
              .onPressed!;
          await tester.tap(
            find.byKey(
              ValueKey('chat_fake_handover_${ChatDemoFixture.member.id}'),
            ),
          );
          await tester.pumpAndSettle();

          expect(staleInput.controller.text, isEmpty);
          if (kind == ChatRoomKind.inquiry) {
            expect(
              tester.widget<TextField>(find.byType(TextField)).enabled,
              isFalse,
            );
            expect(find.byTooltip('보내기'), findsNothing);
          } else {
            expect(find.byType(TextField), findsNothing);
          }
          expect(find.byType(MessageBubble), findsOneWidget);
          expect(
            tester.widget<MessageBubble>(find.byType(MessageBubble)).message,
            before.text,
          );
          final notice = (await tester.runAsync(
            () => store.bind(ChatDemoFixture.host.id).watchRoom(room.id).first,
          ))!.messages.last;
          expect(notice.kind, ChatMessageKind.handover);
          final noticeFinder = find.byKey(
            ValueKey(
              kind == ChatRoomKind.inquiry
                  ? notice.id
                  : 'concert_message_${notice.id}',
            ),
          );
          expect(tester.widget(noticeFinder), isA<SystemMessage>());
          expect(
            tester.getTopLeft(noticeFinder).dy,
            greaterThan(tester.getTopLeft(find.byType(MessageBubble)).dy),
          );
          await captureChatWidget(tester, '$prefix-after');
          if (kind == ChatRoomKind.performance) {
            await tester.tap(find.byTooltip('참여자 보기'));
            await tester.pumpAndSettle();
            expect(
              find.descendant(
                of: find.byKey(
                  ValueKey(
                    'concert_participant_${ChatDemoFixture.applicant.id}',
                  ),
                ),
                matching: find.byType(Text),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: find.byKey(
                  ValueKey('concert_participant_${ChatDemoFixture.member.id}'),
                ),
                matching: find.byType(Text),
              ),
              findsNWidgets(2),
            );
            await tester.tap(find.byTooltip('참여자 닫기'));
            await tester.pumpAndSettle();
          }
          staleSend();
          await tester.pumpAndSettle();
          expect(
            local.read(chatCommandProvider).error,
            isA<ChatException>().having(
              (error) => error.reason,
              'reason',
              ChatFailure.forbidden,
            ),
          );
          expect(
            (await tester.runAsync(
                  () => store
                      .bind(ChatDemoFixture.host.id)
                      .watchRoom(room.id)
                      .first,
                ))!.messages
                .where((message) => message.kind == ChatMessageKind.text)
                .map((message) => message.text),
            [before.text],
          );

          container
              .read(chatDemoActorProvider.notifier)
              .select(ChatDemoFixture.member.id);
          await tester.pumpAndSettle();
          expect(
            tester.widget<TextField>(find.byType(TextField)).enabled,
            isTrue,
          );
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller!.text,
            isEmpty,
          );
          await tester.enterText(find.byType(TextField), '새 대표자 대화');
          await tester.pump();
          staleSend();
          await tester.pumpAndSettle();
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller!.text,
            '새 대표자 대화',
          );
          final newActor = container.read(chatDemoRepositoryProvider)!;
          expect(
            (await tester.runAsync(() => newActor.watchRoom(room.id).first))!
                .messages
                .where((message) => message.kind == ChatMessageKind.text)
                .length,
            1,
          );
          await tester.tap(
            find.byTooltip(kind == ChatRoomKind.inquiry ? '보내기' : '메시지 보내기'),
          );
          await tester.pumpAndSettle();
          final current = container.read(chatDemoRepositoryProvider)!;
          final history = (await tester.runAsync(
            () => current.watchRoom(room.id).first,
          ))!.messages;
          expect(
            history.firstWhere((message) => message.id == before.id),
            same(before),
          );
          expect(history.last.authorId, ChatDemoFixture.member.id);
          expect(history.last.text, '새 대표자 대화');
          await captureChatWidget(tester, '$prefix-successor');
          (container.read(sessionProvider.notifier) as _Session).replace(null);
          await tester.pumpAndSettle();
          expect(find.byType(MessageBubble), findsNothing);
          expect(find.byType(MessageInputBar), findsNothing);
          await captureChatWidget(tester, '$prefix-session-ended');
          (container.read(sessionProvider.notifier) as _Session).replace(
            const Session(accessToken: 'new-fake-session'),
          );
          await tester.pumpAndSettle();
          staleEvent();
          await tester.pumpAndSettle();
          final fresh = container.read(chatDemoRepositoryProvider)!;
          expect(fresh.actor.role, ChatRole.leader);
          expect(await tester.runAsync(() => fresh.rooms().first), isEmpty);
          expect(
            container.read(chatDemoHandoverProvider).error,
            isA<ChatException>().having(
              (error) => error.reason,
              'reason',
              ChatFailure.sessionEnded,
            ),
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  }

  for (final kind in ChatRoomKind.values) {
    testWidgets('$kind 같은 actor의 대표직 복귀 후 옛 콜백은 새 초안과 역할을 바꾸지 않는다', (
      tester,
    ) async {
      final container = await _readyContainer(tester);
      addTearDown(container.dispose);
      final (store, room, handle) = (await tester.runAsync(() async {
        final store = container.read(chatFakeStoreProvider)!;
        final handle = container.read(chatDemoRepositoryProvider)!;
        final inquiry = await handle.openInquiry(ChatDemoFixture.target);
        if (kind == ChatRoomKind.performance) {
          await store
              .bind(ChatDemoFixture.host.id)
              .decideInquiry(inquiry.id, InquiryDecision.accepted);
        }
        final room = (await handle.rooms().first).singleWhere(
          (room) => room.kind == kind,
        );
        await handle.send(room.id, 'original');
        return (store, room, handle);
      }))!;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            home: ChatComposition(
              builder: (_, controls, _) => kind == ChatRoomKind.inquiry
                  ? InquiryChatView(
                      roomId: room.id,
                      onBack: () {},
                      onBrowseRecruitments: () {},
                      demoControls: controls,
                    )
                  : ConcertChatRoomView(
                      roomId: room.id,
                      onBack: () {},
                      demoControls: controls,
                    ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'old term draft');
      await tester.pump();
      final staleSend = tester
          .widget<MessageInputBar>(find.byType(MessageInputBar))
          .onSend!;
      final eventKey = ValueKey(
        'chat_fake_handover_${ChatDemoFixture.member.id}',
      );
      final staleEvent = tester
          .widget<TextButton>(find.byKey(eventKey))
          .onPressed!;
      staleEvent();
      container
          .read(chatDemoHandoverProvider.notifier)
          .apply(
            store,
            ChatDemoFixture.member.id,
            ChatDemoFixture.applicant.id,
            expectedRevision: store
                .bind(ChatDemoFixture.member.id)
                .actor
                .roleRevision,
          );
      await tester.pumpAndSettle();
      expect(container.read(chatDemoRepositoryProvider), same(handle));
      expect(handle.actor.roleRevision, 2);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await tester.enterText(find.byType(TextField), 'returned leader draft');
      await tester.pump();
      staleSend();
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'returned leader draft',
      );
      staleEvent();
      await tester.pumpAndSettle();
      expect(
        container.read(chatDemoHandoverProvider).error,
        isA<ChatException>().having(
          (error) => error.reason,
          'reason',
          ChatFailure.forbidden,
        ),
      );
      final current = (await tester.runAsync(
        () => handle.watchRoom(room.id).first,
      ))!;
      expect(
        current.messages
            .where((message) => message.kind == ChatMessageKind.text)
            .map((message) => message.text),
        ['original'],
      );
      expect(
        current.messages
            .where((message) => message.kind == ChatMessageKind.handover)
            .length,
        2,
      );
      expect(handle.actor.role, ChatRole.leader);
      await tester.tap(find.byKey(eventKey));
      await tester.pumpAndSettle();
      expect(handle.actor.role, ChatRole.member);
      expect(handle.actor.roleRevision, 3);
      expect(
        (await tester.runAsync(() => handle.watchRoom(room.id).first))!.messages
            .where((message) => message.kind == ChatMessageKind.handover)
            .length,
        3,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final restored in [false, true]) {
    testWidgets('초대 시트 이전 임기 확인을 거부한다 restored=$restored', (tester) async {
      final container = await _readyContainer(tester);
      addTearDown(container.dispose);
      final store = container.read(chatFakeStoreProvider)!;
      final inquiry = await container
          .read(chatDemoRepositoryProvider)!
          .openInquiry(ChatDemoFixture.target);
      container
          .read(chatDemoActorProvider.notifier)
          .select(ChatDemoFixture.host.id);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            home: ChatComposition(
              builder: (context, controls, _) => InquiryChatView(
                roomId: inquiry.id,
                onBack: () {},
                onBrowseRecruitments: () {},
                demoControls: controls,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: find.byType(InvitationCard),
              matching: find.byType(AppButton),
            )
            .last,
      );
      await tester.pumpAndSettle();
      container
          .read(chatDemoHandoverProvider.notifier)
          .apply(
            store,
            ChatDemoFixture.host.id,
            ChatDemoFixture.hostMember.id,
            expectedRevision: 0,
          );
      if (restored) {
        container
            .read(chatDemoHandoverProvider.notifier)
            .apply(
              store,
              ChatDemoFixture.hostMember.id,
              ChatDemoFixture.host.id,
              expectedRevision: 1,
            );
      }
      await tester.pumpAndSettle();
      expect(
        find.byType(InvitationCard),
        restored ? findsOneWidget : findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey('inquiry_invitation_confirm')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('inquiry_invitation_confirm')),
        findsNothing,
      );
      final current = container.read(chatDemoRepositoryProvider)!;
      final snapshot = (await tester.runAsync(
        () => current.watchRoom(inquiry.id).first,
      ))!;
      expect(snapshot.decision, InquiryDecision.pending);
      expect(snapshot.membershipGrant, isNull);
      expect(
        snapshot.messages.where(
          (message) => message.kind == ChatMessageKind.invitation,
        ),
        isEmpty,
      );
      if (restored) {
        await tester.tap(
          find
              .descendant(
                of: find.byType(InvitationCard),
                matching: find.byType(AppButton),
              )
              .last,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('inquiry_invitation_confirm')),
        );
        await tester.pumpAndSettle();
        expect(
          (await tester.runAsync(() => current.watchRoom(inquiry.id).first))!
              .decision,
          InquiryDecision.accepted,
        );
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  test('위임 후 세션 전환은 보관된 이벤트와 새 저장소에 이전 데이터를 남기지 않는다', () async {
    final container = _container();
    addTearDown(container.dispose);
    await container.read(sessionProvider.future);
    final oldStore = container.read(chatFakeStoreProvider)!;
    final old = container.read(chatDemoRepositoryProvider)!;
    final room = await old.openInquiry(ChatDemoFixture.target);
    await old.send(room.id, 'old session');
    container
        .read(chatDemoHandoverProvider.notifier)
        .apply(
          oldStore,
          old.actor.id,
          ChatDemoFixture.member.id,
          expectedRevision: old.actor.roleRevision,
        );
    final state = container.read(chatDemoHandoverProvider);
    expect(state.hasError, isFalse);
    (container.read(sessionProvider.notifier) as _Session).replace(
      const Session(accessToken: 'new-fake-session'),
    );
    expect(
      () => oldStore.applyLeaderHandover(
        previousLeaderId: ChatDemoFixture.member.id,
        nextLeaderId: ChatDemoFixture.applicant.id,
        expectedRevision: 1,
      ),
      throwsA(isA<ChatException>()),
    );
    final fresh = container.read(chatDemoRepositoryProvider)!;
    expect(fresh.actor.role, ChatRole.leader);
    expect(await fresh.rooms().first, isEmpty);
    container
        .read(chatDemoHandoverProvider.notifier)
        .apply(
          oldStore,
          ChatDemoFixture.applicant.id,
          ChatDemoFixture.member.id,
          expectedRevision: 0,
        );
    expect(container.read(chatDemoHandoverProvider).hasError, isTrue);
    expect(fresh.actor.role, ChatRole.leader);
    container
        .read(chatDemoHandoverProvider.notifier)
        .apply(
          container.read(chatFakeStoreProvider)!,
          'missing',
          ChatDemoFixture.member.id,
          expectedRevision: 0,
        );
    expect(container.read(chatDemoHandoverProvider).hasError, isTrue);
    expect(fresh.actor.role, ChatRole.leader);
  });

  for (final (flavor, enabled, signedIn) in [
    (Flavor.dev, true, false),
    (Flavor.prod, true, false),
    (Flavor.prod, true, true),
    (Flavor.dev, false, true),
  ]) {
    testWidgets(
      '$flavor flag=$enabled signedIn=$signedIn 차단 조건에서 fake 이벤트를 제공하지 않는다',
      (tester) async {
        final container = await _readyContainer(tester, flavor, enabled);
        addTearDown(container.dispose);
        if (!signedIn) {
          (container.read(sessionProvider.notifier) as _Session).replace(null);
        }
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: ChatComposition(
                builder: (_, controls, target) => Scaffold(body: controls),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(TextButton), findsNothing);
        expect(container.read(chatDemoRepositoryProvider), isNull);
        final blockedStore = FakeChatStore(actors: const []);
        addTearDown(blockedStore.dispose);
        container
            .read(chatDemoHandoverProvider.notifier)
            .apply(
              blockedStore,
              ChatDemoFixture.applicant.id,
              ChatDemoFixture.member.id,
              expectedRevision: 0,
            );
        expect(
          container.read(chatDemoHandoverProvider).error,
          isA<ChatException>().having(
            (error) => error.reason,
            'reason',
            ChatFailure.unavailable,
          ),
        );
      },
    );
  }
}
