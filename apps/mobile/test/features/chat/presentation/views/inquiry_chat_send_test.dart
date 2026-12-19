import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/chat/data/repositories/remote_chat_repository.dart';
import 'package:highfive/features/chat/data/services/chat_service.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/chat_room_view.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_status.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/message/chat_top_bar.dart';
import 'package:highfive/shared/widgets/message/message_bubble.dart';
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

  Future<void> open(WidgetTester tester, {VoidCallback? onBack}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [chatRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: ChatRoomView(roomId: '3', onBack: onBack ?? () {}),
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

  testWidgets('좁은 화면에서 문의 전송 실패 후에도 키보드 위에 초안과 전송 버튼이 보인다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(404, 568)
      ..padding = const FakeViewPadding(top: 32, right: 84, bottom: 34)
      ..viewPadding = const FakeViewPadding(top: 32, right: 84, bottom: 34);
    addTearDown(tester.view.reset);

    api
      ..reply(_detail, chatDetailJson())
      ..fail(_send, 500, 'COMMON_999');
    await open(tester);
    final input = find.byType(TextField);
    await tester.enterText(input, '다음 리허설은 언제인가요?');

    tester.view
      ..padding = const FakeViewPadding(top: 32, right: 84)
      ..viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();

    final send = find.byTooltip('보내기');
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(api.requestsTo(_send), hasLength(1));
    expect(find.byType(ChatStatus), findsOneWidget);
    expect(send.hitTestable(), findsOneWidget);
    expect(tester.getRect(send).bottom, lessThanOrEqualTo(568 - 320));
    expect(tester.getRect(send).right, lessThanOrEqualTo(404 - 84));
    expect(tester.widget<TextField>(input).controller!.text, isNotEmpty);
  });

  for (final profile in [false, true]) {
    testWidgets(
      '${profile ? '밴드' : '공고'} 문의 첫 문장은 키보드로 한 번 보내고 성공 후 말풍선에 남긴다',
      (tester) async {
        api.reply(_detail, {
          ...chatDetailJson(),
          if (profile) ...{
            'inquiryStatus': null,
            'recruitPostId': null,
            'concertId': null,
            'concertTitle': null,
          },
        });
        final pending = api.hold(_send);
        await open(tester);
        final field = find.byType(TextField);
        const content = '첫 공연 문의입니다';
        await tester.enterText(field, content);
        await tester.pump();
        await tester.testTextInput.receiveAction(TextInputAction.send);
        // Dio의 요청 인터셉터가 예약한 다음 이벤트까지 진행한다.
        await tester.pump(Duration.zero);
        expect(api.requestsTo(_send).single.data, {'content': content});
        expect(tester.widget<TextField>(field).controller!.text, content);
        expect(find.byType(AppButtonLoadingDots), findsOneWidget);
        expect(tester.widget<TextField>(field).enabled, isFalse);
        pending.complete(chatMessageJson(1, content: content));
        await tester.pumpAndSettle();
        expect(
          tester.widget<MessageBubble>(find.byType(MessageBubble)).message,
          content,
        );
        expect(tester.widget<TextField>(field).controller!.text, isEmpty);
        expect(api.requestsTo(_send), hasLength(1));
      },
    );
  }

  testWidgets('전송 실패 후 뒤로 가기를 취소하면 글이 남고 직접 다시 보내면 한 번만 표시한다', (tester) async {
    var backs = 0;
    api
      ..reply(_detail, chatDetailJson())
      ..offline(_send);
    await open(tester, onBack: () => backs++);
    const content = '공연 참여할 수 있을까요?';
    final field = find.byType(TextField);
    await tester.enterText(field, content);
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(api.requestsTo(_send), hasLength(1));
    expect(find.byType(MessageBubble), findsNothing);
    final bar = tester.widget<ChatTopBar>(find.byType(ChatTopBar));
    await tester.tap(find.byTooltip(bar.backTooltip));
    await tester.pumpAndSettle();
    expect(backs, 0);
    final buttons = find.descendant(
      of: find.byType(AppDialog),
      matching: find.byType(AppButton),
    );
    await tester.tap(buttons.first);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, content);
    api.reply(_send, chatMessageJson(20, content: content));
    await tester.tap(
      find.byTooltip(
        tester.widget<MessageInputBar>(find.byType(MessageInputBar)).sendLabel,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MessageBubble), findsOneWidget);
    expect(api.requestsTo(_send), hasLength(2));
    await tester.tap(find.byTooltip(bar.backTooltip));
    await tester.pumpAndSettle();
    expect(backs, 1);
    expect(find.byType(AppDialog), findsNothing);
  });

  testWidgets('시스템 뒤로 가기로 초안을 버려도 메시지 전송과 방 나가기를 호출하지 않는다', (tester) async {
    var backs = 0;
    api.reply(_detail, chatDetailJson());
    await open(tester, onBack: () => backs++);
    await tester.enterText(find.byType(TextField), '작성 중');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(backs, 0);
    final buttons = find.descendant(
      of: find.byType(AppDialog),
      matching: find.byType(AppButton),
    );
    await tester.tap(buttons.last);
    await tester.pumpAndSettle();
    expect(backs, 1);
    expect(api.requests.where((r) => r.method == 'POST'), isEmpty);
  });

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
