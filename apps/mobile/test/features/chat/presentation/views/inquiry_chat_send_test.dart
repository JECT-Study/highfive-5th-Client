import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/chat/data/repositories/remote_chat_repository.dart';
import 'package:highfive/features/chat/data/services/chat_service.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/chat_room_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/message/message_input_bar.dart';

import '../../data/chat_api_stub.dart';

const _detail = 'GET /api/v1/chat-rooms/3';
const _send = 'POST /api/v1/chat-rooms/3/messages';
const _counterpartLeft = ValueKey('inquiry_chat_counterpart_left');
const _readOnly = ValueKey('inquiry_chat_read_only');

void main() {
  late ChatApiStub api;
  late RemoteChatRepository repository;

  setUp(() {
    api = ChatApiStub()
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

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [chatRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: ChatRoomView(roomId: '3', onBack: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Figma 1190:10520: 입력창은 남되 글을 넣을 수 없고 전송 버튼이 없다.
  void expectClosedInput(WidgetTester tester) {
    final closed = find.byKey(_counterpartLeft);
    expect(tester.widget<MessageInputBar>(closed).enabled, isFalse);
    expect(find.byType(MessageInputBar), findsOneWidget);
    expect(find.byTooltip('보내기'), findsNothing);
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: closed, matching: find.byType(TextField)),
          )
          .controller!
          .text,
      isEmpty,
    );
  }

  Future<void> openAndSend(WidgetTester tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), '문의');
    await tester.pump();
    await tester.tap(find.byTooltip('보내기'));
    await tester.pumpAndSettle();
  }

  testWidgets('두 밴드의 대표자여도 bandId 없이 한 번만 보낸다', (tester) async {
    api
      ..reply(_detail, chatDetailJson(myBandIds: [2, 3]))
      ..reply(_send, chatMessageJson(1, content: '문의'));
    await openAndSend(tester);
    expect(api.requestsTo(_send).single.data, {'content': '문의'});
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('상대가 나간 문의방은 입력창 대신 나갔다는 안내를 보인다', (tester) async {
    api.reply(_detail, {
      ...chatDetailJson(canWrite: false),
      'counterpartLeft': true,
    });
    await open(tester);
    expect(find.byKey(_readOnly), findsNothing);
    expectClosedInput(tester);
  });

  testWidgets('보내는 중 상대가 나가면(CHAT_014) 입력창을 닫고 나갔다는 안내로 바꾼다', (tester) async {
    api.reply(_detail, chatDetailJson());
    await open(tester);
    api
      ..fail(_send, 409, 'CHAT_014')
      ..reply(_detail, {
        ...chatDetailJson(canWrite: false),
        'counterpartLeft': true,
      });
    await tester.enterText(find.byType(TextField), '문의');
    await tester.pump();
    await tester.tap(find.byTooltip('보내기'));
    await tester.pumpAndSettle();

    expect(api.requestsTo(_send), hasLength(1));
    expectClosedInput(tester);
  });

  testWidgets('작성 권한만 없는 팀원은 대표자 안내를 보고 나갔다는 안내는 보지 않는다', (tester) async {
    api.reply(_detail, chatDetailJson(canWrite: false));
    await open(tester);
    expect(find.byKey(_readOnly), findsOneWidget);
    expect(find.byKey(_counterpartLeft), findsNothing);
  });
}
