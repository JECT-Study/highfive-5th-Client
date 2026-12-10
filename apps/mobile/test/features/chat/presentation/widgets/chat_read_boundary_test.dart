import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/chat_room_view.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_read_boundary.dart';
import 'package:highfive/shared/theme/app_theme.dart';

Future<void> _show(
  WidgetTester tester,
  ChatRepository repository,
  String roomId, {
  GlobalKey<NavigatorState>? navigatorKey,
  ValueNotifier<bool>? active,
  bool resumed = true,
}) async {
  if (resumed) {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  }
  final room = ChatRoomView(roomId: roomId, onBack: () {});
  await tester.pumpWidget(
    ProviderScope(
      overrides: [chatRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        navigatorKey: navigatorKey,
        home: active == null
            ? room
            : ValueListenableBuilder(
                valueListenable: active,
                builder: (_, enabled, child) =>
                    TickerMode(enabled: enabled, child: child!),
                child: room,
              ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<int> _unread(
  WidgetTester tester,
  ChatRepository repository,
  String roomId,
) async {
  final snapshots = <ChatRoom>[];
  final subscription = repository.watchRoom(roomId).listen(snapshots.add);
  addTearDown(subscription.cancel);
  // 새 스트림의 전달과 취소를 fake clock 밖에서 await하지 않는다.
  await tester.pump();
  return snapshots.last.unreadCount;
}

void main() {
  late FakeChatStore store;
  late FakeChatRepository host;
  late FakeChatRepository applicant;
  late ChatRoom room;

  setUp(() async {
    store = FakeChatStore(actors: ChatDemoFixture.actors);
    host = store.bind(ChatDemoFixture.host.id);
    applicant = store.bind(ChatDemoFixture.applicant.id);
    room = await applicant.openInquiry(ChatDemoFixture.target);
  });
  tearDown(() => store.dispose());

  testWidgets('행 관찰을 쓰지 않는 기존 경계는 명시한 메시지까지만 fake 읽음을 유지한다', (tester) async {
    await host.send(room.id, 'first');
    await host.send(room.id, 'second');
    final snapshots = <ChatRoom>[];
    final subscription = applicant.watchRoom(room.id).listen(snapshots.add);
    addTearDown(subscription.cancel);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    final firstId = snapshots.last.messages.first.id;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [chatRepositoryProvider.overrideWithValue(applicant)],
        child: MaterialApp(
          home: ChatReadBoundary(
            roomId: room.id,
            throughMessageId: firstId,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(await _unread(tester, applicant, room.id), 1);
  });

  testWidgets('초기 lifecycle 미확인 때는 남기고 첫 resumed 이후에만 읽는다', (tester) async {
    tester.binding.resetInternalState();
    await host.send(room.id, '초기 수신');
    await _show(tester, applicant, room.id, resumed: false);
    expect(tester.binding.lifecycleState, isNull);
    expect(await _unread(tester, applicant, room.id), 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(await _unread(tester, applicant, room.id), 0);
  });

  testWidgets('현재 방을 그린 뒤에만 읽고 다른 방은 그대로 남긴다', (tester) async {
    final other = await applicant.openInquiry(
      InquiryTarget(
        postId: 'other',
        concertId: 'other-concert',
        title: '다른 공연',
        details: const [],
        host: ChatDemoFixture.target.host,
        applicant: ChatDemoFixture.target.applicant,
      ),
    );
    await host.send(room.id, '현재 방');
    await host.send(other.id, '다른 방');

    await _show(tester, applicant, room.id);

    expect(await _unread(tester, applicant, room.id), 0);
    expect(await _unread(tester, applicant, other.id), 1);
  });

  testWidgets('다른 route가 덮은 동안 새 메시지를 읽지 않고 복귀 후 읽는다', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await _show(tester, applicant, room.id, navigatorKey: navigator);
    final closed = navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: SizedBox.expand()),
      ),
    );
    await tester.pumpAndSettle();
    await host.send(room.id, '덮인 방의 수신');
    await tester.pumpAndSettle();
    expect(await _unread(tester, applicant, room.id), 1);

    navigator.currentState!.pop();
    await closed;
    await tester.pumpAndSettle();
    expect(await _unread(tester, applicant, room.id), 0);
  });

  testWidgets('비활성 하단 탭의 방은 읽지 않고 활성화 후 읽는다', (tester) async {
    final active = ValueNotifier(false);
    addTearDown(active.dispose);
    await host.send(room.id, '비활성 탭 수신');
    await _show(tester, applicant, room.id, active: active);
    expect(await _unread(tester, applicant, room.id), 1);

    active.value = true;
    await tester.pumpAndSettle();
    expect(await _unread(tester, applicant, room.id), 0);
  });

  testWidgets('백그라운드 수신은 남기고 앱 복귀 후 보인 방만 읽는다', (tester) async {
    await _show(tester, applicant, room.id);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await host.send(room.id, '백그라운드 수신');
    await tester.pumpAndSettle();
    expect(await _unread(tester, applicant, room.id), 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(await _unread(tester, applicant, room.id), 0);
  });
}
