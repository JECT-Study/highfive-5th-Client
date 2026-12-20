import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/chat_inbox_item.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/chat_room_summary.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/chat_list_view.dart';
import 'package:highfive/features/chat/presentation/views/chat_room_view.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_read_boundary.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_status.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_skeleton.dart';
import 'package:highfive/shared/widgets/app_tab_list.dart';
import 'package:highfive/shared/widgets/loading_view.dart';
import 'package:highfive/shared/widgets/message/inquiry_list_item.dart';

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  final directory = Platform.environment['CHAT_EVIDENCE_DIR'];
  if (directory == null) return;
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$directory/$name.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> _select(WidgetTester tester, int index) async {
  await tester.tap(
    find
        .descendant(of: find.byType(AppTabList), matching: find.byType(InkWell))
        .at(index),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('탭 필터·방 진입·복귀가 연결되고 다른 방은 미확인으로 남는다', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final store = FakeChatStore(actors: ChatDemoFixture.actors);
    addTearDown(store.dispose);
    final applicant = store.bind(ChatDemoFixture.applicant.id);
    final host = store.bind(ChatDemoFixture.host.id);
    final room = await applicant.openInquiry(ChatDemoFixture.target);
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
    await host.send(room.id, '첫 수신');
    await host.send(other.id, '다른 방 수신');
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [chatRepositoryProvider.overrideWithValue(applicant)],
        child: MaterialApp(
          theme: AppTheme.light,
          navigatorKey: navigator,
          home: ChatListView(
            onOpenRoom: (id) => navigator.currentState!.push<void>(
              MaterialPageRoute(
                builder: (_) => ChatReadBoundary(
                  roomId: id,
                  child: ChatRoomView(
                    roomId: id,
                    onBack: () => navigator.currentState!.pop(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(InquiryListItem), findsNWidgets(2));

    await _select(tester, 1);
    expect(find.byKey(const ValueKey('chat_inbox_empty')), findsOneWidget);
    await _select(tester, 2);
    await tester.tap(find.byKey(ValueKey('chat_inbox_room_${room.id}')));
    await tester.pumpAndSettle();
    expect(find.byType(ChatRoomView), findsOneWidget);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();

    expect(tester.widget<AppTabList>(find.byType(AppTabList)).selectedIndex, 2);
    final counts = {
      for (final widget in tester.widgetList<InquiryListItem>(
        find.byType(InquiryListItem),
      ))
        widget.key: widget.unreadCount,
    };
    expect(counts, {
      ValueKey('chat_inbox_room_${room.id}'): 0,
      ValueKey('chat_inbox_room_${other.id}'): 1,
    });
    await _select(tester, 3);
    expect(find.byKey(const ValueKey('chat_inbox_empty')), findsOneWidget);
  });

  testWidgets('대기와 실패를 빈 목록으로 표시하지 않는다', (tester) async {
    final stream = StreamController<List<ChatRoomSummary>>();
    addTearDown(stream.close);
    final store = FakeChatStore(actors: ChatDemoFixture.actors);
    addTearDown(store.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(
            store.bind(ChatDemoFixture.applicant.id),
          ),
          chatRoomsProvider(ChatInboxTab.all)
              .overrideWith((_) => stream.stream),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: ChatListView(onOpenRoom: (_) {}),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(LoadingView), findsOneWidget);
    expect(find.byType(AppSkeleton), findsOneWidget);
    expect(find.byKey(const ValueKey('chat_inbox_empty')), findsNothing);

    stream.addError(const ChatException(ChatFailure.unavailable));
    await tester.pumpAndSettle();
    expect(find.byType(AppSkeleton), findsNothing);
    expect(find.byType(ChatStatus), findsOneWidget);
    expect(find.byKey(const ValueKey('chat_inbox_empty')), findsNothing);
  });

  testWidgets('실제 수신함 화면과 네 탭을 headless로 캡처한다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 812);
    tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final loader = FontLoader('Pretendard');
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        loader.addFont(
          rootBundle.load('assets/fonts/pretendard/Pretendard-$weight.otf'),
        );
      }
      await loader.load();
    });
    final store = FakeChatStore(
      actors: ChatDemoFixture.actors,
      clock: () => DateTime(2026, 11, 28, 15, 31),
    );
    addTearDown(store.dispose);
    final applicant = store.bind(ChatDemoFixture.applicant.id);
    final room = await applicant.openInquiry(ChatDemoFixture.target);
    await store
        .bind(ChatDemoFixture.host.id)
        .send(room.id, '소음공장 팀에서 단체 채팅에 초대했어요.');
    final key = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [chatRepositoryProvider.overrideWithValue(applicant)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: RepaintBoundary(
            key: key,
            child: ChatListView(
              onBack: () => Navigator.of(key.currentContext!).maybePop(),
              onOpenRoom: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (var index = 0; index < 4; index++) {
      await _select(tester, index);
      await _capture(tester, key, 'inbox-tab-$index');
    }
  });
}
