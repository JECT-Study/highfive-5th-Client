import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/chat/data/repositories/remote_chat_repository.dart';
import 'package:highfive/features/chat/data/services/chat_service.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/chat_room_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_chip_group.dart';
import 'package:highfive/shared/widgets/message/message_input_bar.dart';

import '../../data/chat_api_stub.dart';

const _send = 'POST /api/v1/chat-rooms/3/messages';

void main() {
  late ChatApiStub api;
  late RemoteChatRepository repository;

  setUp(() {
    api = ChatApiStub()
      ..reply('GET /api/v1/chat-rooms/3', chatDetailJson(myBandIds: [2, 3]))
      ..reply('GET /api/v1/chat-rooms/3/messages', chatPageJson([]));
    repository = RemoteChatRepository(
      service: ChatService(chatTestDio(api)),
      myBands: chatTestMemberships(api),
      socket: FakeChatSocket(),
      readAccessToken: () async => 'test',
      expiry: SessionExpiry(),
    );
  });
  tearDown(() => repository.dispose());

  Future<void> open(WidgetTester tester, RemoteChatRepository session) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [chatRepositoryProvider.overrideWithValue(session)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: ChatRoomView(roomId: '3', onBack: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openAndSend(WidgetTester tester) async {
    await open(tester, repository);
    await tester.enterText(find.byType(TextField), '문의');
    await tester.pump();
    await tester.tap(find.byTooltip('보내기'));
    await tester.pumpAndSettle();
  }

  testWidgets('두 밴드에 소속이어도 서버가 허용하면 bandId 없이 한 번만 보낸다', (tester) async {
    api.reply(_send, chatMessageJson(1, content: '문의'));
    await openAndSend(tester);
    expect(api.requestsTo(_send).single.data, {'content': '문의'});
    expect(find.byType(AppChipGroup), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('같은 방 번호로 계정을 바꿔도 이전 발신 밴드와 초안은 전달되지 않는다', (tester) async {
    api.fail(_send, 400, 'CHAT_005');
    await openAndSend(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(AppChipGroup),
        matching: find.text('소음공장'),
      ),
    );
    await tester.pumpAndSettle();
    final stale = tester
        .widget<MessageInputBar>(find.byType(MessageInputBar))
        .onSend!;
    final next = RemoteChatRepository(
      service: ChatService(chatTestDio(api)),
      myBands: chatTestMemberships(api),
      socket: FakeChatSocket(),
      readAccessToken: () async => 'next',
      expiry: SessionExpiry(),
    );
    addTearDown(next.dispose);
    await open(tester, next);
    stale();
    await tester.pumpAndSettle();
    expect(api.requestsTo(_send), hasLength(1));
    expect(find.byType(AppChipGroup), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('CHAT_005 후 선택과 취소는 초안을 유지하고 명시적으로 보낼 때만 bandId를 넣는다', (
    tester,
  ) async {
    api
      ..fail(_send, 400, 'CHAT_005')
      ..fail(_send, 403, 'AUTH_005')
      ..reply(_send, chatMessageJson(1, content: '문의'));
    await openAndSend(tester);
    final chips = find.byType(AppChipGroup);
    final team = find.descendant(of: chips, matching: find.text('소음공장'));
    String draft() =>
        tester.widget<TextField>(find.byType(TextField)).controller!.text;
    await tester.tap(team);
    await tester.pumpAndSettle();
    await tester.tap(team);
    await tester.pumpAndSettle();
    expect(
      tester.widget<MessageInputBar>(find.byType(MessageInputBar)).onSend,
      isNull,
    );
    expect(draft(), '문의');
    expect(api.requestsTo(_send), hasLength(1));

    await tester.tap(team);
    await tester.pumpAndSettle();
    final send = tester
        .widget<MessageInputBar>(find.byType(MessageInputBar))
        .onSend!;
    send();
    send();
    await tester.pumpAndSettle();
    expect(draft(), '문의');
    expect(api.requestsTo(_send).map((r) => r.data), [
      {'content': '문의'},
      {'content': '문의', 'bandId': 2},
    ]);
    await tester.tap(find.byTooltip('보내기'));
    await tester.pumpAndSettle();
    expect(draft(), isEmpty);
    expect(api.requestsTo(_send), hasLength(3));
  });
}
