import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/chat/data/repositories/remote_chat_repository.dart';
import 'package:highfive/features/chat/data/services/chat_service.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/concert_chat_room_view.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_date_separator.dart';
import 'package:highfive/shared/theme/app_component_tokens.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_bottom_sheet.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/app_icon.dart';
import 'package:highfive/shared/widgets/app_list_row.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/message/chat_top_bar.dart';
import 'package:highfive/shared/widgets/message/message_bubble.dart';
import 'package:highfive/shared/widgets/message/message_input_bar.dart';
import 'package:highfive/shared/widgets/message/system_message.dart';

import '../../data/chat_api_stub.dart';

const _path = '/api/v1/chat-rooms/3';
const _detail = 'GET $_path';
const _history = 'GET $_path/messages';
const _read = 'PATCH $_path/read';
const _send = 'POST $_path/messages';
const _leave = 'POST $_path/leave';
Finder _inSheet(Type type) => find.descendant(
  of: find.byType(AppBottomSheet),
  matching: find.byType(type),
);

Finder _menuIcon(String key, AppIcons icon) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byWidgetPredicate((w) => w is AppIcon && w.icon == icon),
);

const _teams = [
  {'bandId': 5, 'name': '새벽', 'profileImageUrl': null},
  {'bandId': 2, 'name': '해질녘', 'profileImageUrl': null},
  {'bandId': 8, 'name': '파도', 'profileImageUrl': null},
];

Map<String, Object?> _concert({bool canWrite = false, bool canLeave = false}) =>
    {
      ...chatDetailJson(myBandIds: [5, 2, 8], canWrite: canWrite),
      'type': 'CONCERT',
      'inquiryStatus': null,
      'recruitPostId': null,
      'targetBand': null,
      'inquirerBand': null,
      'participantBands': _teams,
      'canLeave': canLeave,
      'myLastReadMessageId': 9,
    };

Future<FakeChatSocket> _mount(
  WidgetTester tester,
  ChatApiStub api, {
  bool participants = false,
  Future<List<ChatActor>> Function(int)? loadMembers,
  String? viewerUserId,
  VoidCallback? onBack,
}) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  final socket = FakeChatSocket();
  final repository = RemoteChatRepository(
    viewerUserId: viewerUserId,
    service: ChatService(chatTestDio(api)),
    myBands: chatTestMemberships(api),
    socket: socket,
    readAccessToken: () async => 'test-token',
    expiry: SessionExpiry(),
  );
  addTearDown(repository.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        chatRepositoryProvider.overrideWithValue(repository),
        if (loadMembers != null)
          chatBandMembersLoaderProvider.overrideWithValue(loadMembers),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: ConcertChatRoomView(
          roomId: '3',
          onBack: onBack ?? () {},
          showParticipants: participants,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return socket;
}

Finder get _sendButton => find.descendant(
  of: find.byType(MessageInputBar),
  matching: find.byType(AppIconButton),
);

void main() {
  testWidgets('공연방도 날짜가 바뀐 첫 메시지 위에만 날짜를 보인다', (tester) async {
    final api = ChatApiStub()
      ..reply(_detail, _concert())
      ..reply(_history, {
        'messages': [
          for (final (id, day) in [(12, 30), (11, 30), (10, 29)])
            {...chatMessageJson(id), 'createdAt': '2026-11-${day}T14:00:00'},
        ],
        'hasNext': false,
      })
      ..reply(_read, null);
    await _mount(tester, api);
    final dates = find.byType(ChatDateSeparator);
    expect(dates, findsNWidgets(2));
    double bubble(int id) =>
        tester.getTopLeft(find.byKey(ValueKey('concert_message_$id'))).dy;
    // 목록이 뒤집혀 있어 늦은 날짜가 먼저 나온다.
    expect(tester.getTopLeft(dates.last).dy, lessThan(bubble(10)));
    expect(tester.getTopLeft(dates.first).dy, greaterThan(bubble(10)));
    expect(tester.getTopLeft(dates.first).dy, lessThan(bubble(11)));
  });

  testWidgets('공연방의 대화를 위로 스크롤하면 서버 커서로 이전 페이지를 받아 표시한다', (tester) async {
    final ids = List.generate(30, (index) => 40 - index);
    final api = ChatApiStub()
      ..reply(_detail, {..._concert(), 'myLastReadMessageId': 40})
      ..reply(_history, chatPageJson(ids, hasNext: true, nextCursor: 11))
      ..reply(_history, chatPageJson([10]))
      ..reply(_read, null);
    await _mount(tester, api);
    expect(api.requestsTo(_history), hasLength(1));
    final scrollable = find.descendant(
      of: find.byKey(const ValueKey('concert_chat_messages')),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(scrollable).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(api.requestsTo(_history).last.queryParameters['before'], 11);
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('메시지 10'), findsOneWidget);
    expect(api.requestsTo(_history), hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('공연 팀원은 첫 읽음을 즉시 보내고 연달아 보인 메시지는 최신 위치로 묶는다', (tester) async {
    final api = ChatApiStub()
      ..reply(_detail, _concert())
      ..reply(_history, chatPageJson([10]))
      ..reply(_read, null);
    final socket = await _mount(tester, api);
    final bar = tester.widget<ChatTopBar>(find.byType(ChatTopBar));
    expect(bar.title, 'Loud Sunday');
    expect(bar.showMore, isTrue);
    expect(find.byType(MessageInputBar), findsNothing);
    expect(api.requestsTo(_read).last.data, {'lastReadMessageId': 10});
    final fromTeammate = tester.widget<MessageBubble>(
      find.byKey(const ValueKey('concert_message_10')),
    );
    expect(fromTeammate.direction, MessageBubbleDirection.received);
    expect(find.text('밴드2 대표'), findsOneWidget);
    expect(fromTeammate.bandLabel, isNull);

    socket.open();
    await tester.pumpAndSettle();
    // 예전에 참가했던 밴드는 현재 참여 팀 목록에 없을 수 있다.
    final late = {
      ...chatMessageJson(11, bandId: 99, content: '이전 팀의 메시지'),
      'senderNickname': null,
    };
    api.reply(_history, {
      'messages': [late, chatMessageJson(10)],
      'hasNext': false,
    });
    socket.push('/topic/chat-rooms/3', late);
    await tester.pumpAndSettle();
    expect(find.text('이전 팀의 메시지'), findsOneWidget);
    socket.push('/topic/chat-rooms/3', chatMessageJson(12));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('concert_message_12')), findsOneWidget);
    expect(api.requestsTo(_read), hasLength(1));
    await tester.pump(const Duration(seconds: 2));
    expect(api.requestsTo(_read).map((request) => request.data), [
      {'lastReadMessageId': 10},
      {'lastReadMessageId': 12},
    ]);
    expect(tester.takeException(), isNull);
  });

  for (final signOut in [false, true]) {
    testWidgets(
      signOut ? '세션을 종료하면 공연방의 대기 중 읽음을 버린다' : '공연방을 닫으면 대기 중인 마지막 읽음을 한 번 보낸다',
      (tester) async {
        final api = ChatApiStub()
          ..reply(_detail, _concert())
          ..reply(_history, chatPageJson([10]))
          ..reply(_read, null);
        final socket = await _mount(tester, api);
        socket.open();
        await tester.pumpAndSettle();
        socket.push('/topic/chat-rooms/3', chatMessageJson(11));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('concert_message_11')),
          findsOneWidget,
        );
        expect(api.requestsTo(_read), hasLength(1));

        if (signOut) {
          final container = ProviderScope.containerOf(
            tester.element(find.byType(ConcertChatRoomView)),
            listen: false,
          );
          container.read(chatRepositoryProvider)!.dispose();
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        final expected = [
          {'lastReadMessageId': 10},
          if (!signOut) {'lastReadMessageId': 11},
        ];
        expect(api.requestsTo(_read).map((request) => request.data), expected);
        await tester.pump(const Duration(seconds: 2));
        expect(api.requestsTo(_read).map((request) => request.data), expected);
      },
    );
  }

  testWidgets('팀원 조회가 일부 실패해도 성공한 명단을 유지하고 재시도 뒤 겸임자는 한 명으로 센다', (
    tester,
  ) async {
    final api = ChatApiStub()
      ..reply(_detail, _concert())
      ..reply(_history, chatPageJson([]));
    final calls = <int, int>{};
    await _mount(
      tester,
      api,
      participants: true,
      loadMembers: (bandId) async {
        calls[bandId] = (calls[bandId] ?? 0) + 1;
        if (bandId == 2 && calls[bandId] == 1) {
          throw StateError('테스트용 조회 실패');
        }
        if (bandId == 8) return const [];
        return [
          ChatActor(
            id: '41',
            teamId: '$bandId',
            name: '겸임 팀원',
            role: ChatRole.member,
          ),
          if (bandId == 5)
            const ChatActor(
              id: '42',
              teamId: '5',
              name: '새벽 대표',
              role: ChatRole.leader,
            ),
        ];
      },
    );
    expect(find.text('새벽 대표'), findsOneWidget);
    expect(find.text('참여자 2명'), findsNothing);
    final retry = find.byKey(const ValueKey('concert_participants_retry_2'));
    await tester.ensureVisible(retry);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.text('참여자 2명'), findsOneWidget);
    expect(find.text('겸임 팀원'), findsNWidgets(2));
    expect(calls, {5: 1, 2: 2, 8: 1});
  });

  testWidgets('참여 패널에는 서버가 보낸 팀이 라인업 순서대로 나오고 가상의 개인은 없다', (tester) async {
    final api = ChatApiStub()
      ..reply(_detail, _concert())
      ..reply(_history, chatPageJson([]));
    await _mount(tester, api, participants: true);
    final positions = [
      for (final band in _teams)
        tester.getTopLeft(find.text(band['name']! as String)).dy,
    ];
    expect(positions, orderedEquals(positions.toList()..sort()));
    expect(find.byType(CircleAvatar), findsNothing);
    expect(find.byType(MessageInputBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('다른 팀의 대표자를 겸한 팀원에게도 동료 대표가 보낸 메시지는 수신으로 보인다', (tester) async {
    final teammate = {
      ...chatMessageJson(10, bandId: 2),
      'senderUserId': 42,
      'senderNickname': '이웃 대표',
    };
    final api = ChatApiStub()
      ..reply(_detail, _concert(canWrite: true))
      ..reply(_history, {
        'messages': [teammate],
        'hasNext': false,
      })
      ..reply(_read, null);
    await _mount(tester, api, viewerUserId: '73');

    expect(find.byType(MessageInputBar), findsOneWidget);
    final bubble = tester.widget<MessageBubble>(
      find.byKey(const ValueKey('concert_message_10')),
    );
    expect(bubble.direction, MessageBubbleDirection.received);
    expect(bubble.senderName, teammate['senderNickname']);
    expect(bubble.bandLabel, isNull);
  });

  testWidgets('두 팀 모두의 대표자가 보낸 메시지는 senderBands의 두 팀을 함께 표시한다', (tester) async {
    final api = ChatApiStub()
      ..reply(_detail, {
        ..._concert(),
        'myBandIds': [2],
      })
      ..reply(_history, {
        'messages': [
          {
            ...chatMessageJson(10, bandId: 5),
            'senderUserId': 42,
            'senderBands': [_teams[0], _teams[2]],
          },
          {...chatMessageJson(11, bandId: 8), 'senderUserId': 43},
        ],
        'hasNext': false,
      })
      ..reply(_read, null);
    await _mount(tester, api, viewerUserId: '73');

    String? label(int id) => tester
        .widget<MessageBubble>(find.byKey(ValueKey('concert_message_$id')))
        .bandLabel;
    expect(label(10), allOf(contains('새벽'), contains('파도')));
    expect(label(11), allOf(contains('파도'), isNot(contains('새벽'))));
  });

  testWidgets('동일 밴드로 보낸 이전 대화도 재입장 시 작성자 ID로 구분한다', (tester) async {
    final mine = {...chatMessageJson(10), 'senderUserId': 73};
    final removed = {...chatMessageJson(11), 'senderUserId': null};
    final previousLeader = {...chatMessageJson(12), 'senderUserId': 42};
    final api = ChatApiStub()
      ..reply(_detail, _concert(canWrite: true))
      ..reply(_history, chatPageJson([]))
      ..reply(_send, mine, status: 201)
      ..reply(_read, null);
    MessageBubble bubble(int id) => tester.widget<MessageBubble>(
      find.byKey(ValueKey('concert_message_$id')),
    );
    await _mount(tester, api, viewerUserId: '73');
    await tester.enterText(find.byType(TextField), '메시지 10');
    await tester.pump();
    await tester.tap(_sendButton);
    await tester.pumpAndSettle();
    expect(bubble(10).direction, MessageBubbleDirection.sent);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    api
      ..reply(_detail, _concert())
      ..reply(_history, {
        'messages': [previousLeader, removed, mine],
        'hasNext': false,
      });
    await _mount(tester, api, viewerUserId: '73');
    expect(find.byType(MessageInputBar), findsNothing);
    expect(bubble(10).direction, MessageBubbleDirection.sent);
    expect(bubble(11).direction, MessageBubbleDirection.received);
    expect(bubble(12).direction, MessageBubbleDirection.received);
  });

  testWidgets('사용자 ID가 없으면 작성 권한만으로 같은 팀 메시지를 내 것으로 표시하지 않는다', (tester) async {
    final api = ChatApiStub()
      ..reply(_detail, _concert(canWrite: true))
      ..reply(_history, chatPageJson([10]))
      ..reply(_read, null);
    await _mount(tester, api);
    final bubble = tester.widget<MessageBubble>(
      find.byKey(const ValueKey('concert_message_10')),
    );
    expect(bubble.direction, MessageBubbleDirection.received);
    expect(bubble.senderName, isNotNull);
  });

  testWidgets('진행 중인 공연방의 더보기에는 신고가 있고 차단과 나가기는 없다', (tester) async {
    final api = ChatApiStub()
      ..reply(_detail, _concert(canLeave: false))
      ..reply(_history, chatPageJson([]));
    await _mount(tester, api);
    final bar = tester.widget<ChatTopBar>(find.byType(ChatTopBar));
    await tester.tap(find.byTooltip(bar.moreTooltip));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chat_room_menu_report')), findsOneWidget);
    expect(find.byKey(const ValueKey('chat_room_menu_alerts')), findsOneWidget);
    expect(find.byKey(const ValueKey('chat_room_menu_block')), findsNothing);
    expect(find.byKey(const ValueKey('chat_room_menu_leave')), findsNothing);
    expect(_inSheet(AppListRow), findsNWidgets(2));
    expect(_inSheet(TextButton), findsNothing);
    expect(_inSheet(Divider), findsNothing);
    expect(_menuIcon('chat_room_menu_alerts', AppIcons.bellSlash), findsOne);
    expect(_menuIcon('chat_room_menu_report', AppIcons.report), findsOne);
    final close = find.byKey(const ValueKey('chat_room_menu_close'));
    expect(close, findsOneWidget);
    expect(tester.widget<AppButton>(close).variant, AppButtonVariant.weak);
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    expect(
      top(find.byKey(const ValueKey('chat_room_menu_alerts'))),
      lessThan(top(find.byKey(const ValueKey('chat_room_menu_report')))),
    );
    expect(
      top(find.byKey(const ValueKey('chat_room_menu_report'))),
      lessThan(top(close)),
    );
    await tester.tapAt(tester.getCenter(find.byType(ChatTopBar)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chat_room_menu_report')), findsNothing);
    expect(find.byType(ChatTopBar), findsOneWidget);
  });

  testWidgets('공연방 더보기의 닫기는 나가기나 화면 이동 없이 시트만 닫는다', (tester) async {
    final api = ChatApiStub()
      ..reply(_detail, _concert(canLeave: true))
      ..reply(_history, chatPageJson([]));
    var backedOut = 0;
    await _mount(tester, api, onBack: () => backedOut++);
    final bar = tester.widget<ChatTopBar>(find.byType(ChatTopBar));
    await tester.tap(find.byTooltip(bar.moreTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chat_room_menu_close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chat_room_menu_report')), findsNothing);
    expect(find.byType(ChatTopBar), findsOneWidget);
    expect(api.requestsTo(_leave), isEmpty);
    expect(backedOut, 0);
  });

  testWidgets('나가기가 허용된 공연방 더보기는 알림·신고·빨간 나가기·닫기 순서의 아이콘 행이다', (tester) async {
    final api = ChatApiStub()
      ..reply(_detail, _concert(canLeave: true))
      ..reply(_history, chatPageJson([]));
    await _mount(tester, api);
    final bar = tester.widget<ChatTopBar>(find.byType(ChatTopBar));
    await tester.tap(find.byTooltip(bar.moreTooltip));
    await tester.pumpAndSettle();
    expect(_inSheet(AppListRow), findsNWidgets(3));
    expect(_inSheet(TextButton), findsNothing);
    expect(_inSheet(Divider), findsNothing);
    expect(find.byKey(const ValueKey('chat_room_menu_block')), findsNothing);
    expect(_menuIcon('chat_room_menu_alerts', AppIcons.bellSlash), findsOne);
    expect(_menuIcon('chat_room_menu_report', AppIcons.report), findsOne);
    expect(_menuIcon('chat_room_menu_leave', AppIcons.trashBin), findsOne);
    final leave = find.byKey(const ValueKey('chat_room_menu_leave'));
    expect(tester.widget<AppListRow>(leave).destructive, isTrue);
    expect(
      tester
          .widget<AppListRow>(
            find.byKey(const ValueKey('chat_room_menu_report')),
          )
          .destructive,
      isFalse,
    );
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    final close = find.byKey(const ValueKey('chat_room_menu_close'));
    expect(
      top(find.byKey(const ValueKey('chat_room_menu_alerts'))),
      lessThan(top(find.byKey(const ValueKey('chat_room_menu_report')))),
    );
    expect(
      top(find.byKey(const ValueKey('chat_room_menu_report'))),
      lessThan(top(leave)),
    );
    expect(top(leave), lessThan(top(close)));
  });

  testWidgets('공연방 더보기를 열어 둔 채 나가기 권한이 사라지면 나가기 행이 빠진다', (tester) async {
    final api = ChatApiStub()
      ..reply(_detail, _concert(canLeave: true))
      ..reply(_history, chatPageJson([]));
    await _mount(tester, api);
    final bar = tester.widget<ChatTopBar>(find.byType(ChatTopBar));
    await tester.tap(find.byTooltip(bar.moreTooltip));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chat_room_menu_leave')), findsOneWidget);
    api.reply(_detail, _concert(canLeave: false));
    ProviderScope.containerOf(tester.element(find.byType(ConcertChatRoomView)))
        .invalidate(chatRoomProvider('3'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chat_room_menu_leave')), findsNothing);
    expect(find.byKey(const ValueKey('chat_room_menu_report')), findsOneWidget);
    expect(find.byKey(const ValueKey('chat_room_menu_close')), findsOneWidget);
    expect(api.requestsTo(_leave), isEmpty);
  });

  testWidgets('나가기 허용된 공연에서는 취소와 확인을 구분해 서버에 한 번만 요청한다', (tester) async {
    final api = ChatApiStub()
      ..reply(_detail, _concert(canLeave: true))
      ..reply(_history, chatPageJson([]))
      ..reply(_leave, null);
    var backedOut = 0;
    await _mount(tester, api, onBack: () => backedOut++);
    final bar = tester.widget<ChatTopBar>(find.byType(ChatTopBar));
    expect(bar.showMore, isTrue);
    final actions = find.descendant(
      of: find.byType(AppDialog),
      matching: find.byType(AppButton),
    );
    await tester.tap(find.byTooltip(bar.moreTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chat_room_menu_leave')));
    await tester.pumpAndSettle();
    await tester.tap(actions.first);
    await tester.pumpAndSettle();
    expect(api.requestsTo(_leave), isEmpty);
    await tester.tap(find.byTooltip(bar.moreTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chat_room_menu_leave')));
    await tester.pumpAndSettle();
    await tester.tap(actions.last);
    await tester.pumpAndSettle();
    expect(api.requestsTo(_leave), hasLength(1));
    expect(backedOut, 1);
  });

  testWidgets('비대칭 안전 영역과 키보드가 바뀌어도 공연 대화와 입력창을 같은 폭으로 맞춘다', (tester) async {
    const size = Size(466, 678);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);

    final api = ChatApiStub()
      ..reply(_detail, _concert(canWrite: true))
      ..reply(_history, chatPageJson([9]));
    await _mount(tester, api);
    for (final padding in [
      const FakeViewPadding(right: 84, bottom: 34),
      const FakeViewPadding(left: 84, bottom: 34),
    ]) {
      tester.view.viewPadding = padding;
      for (final keyboard in [0.0, 262.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        tester.view.padding = FakeViewPadding(
          left: padding.left,
          right: padding.right,
          bottom: keyboard > 0 ? 0 : padding.bottom,
        );
        await tester.pumpAndSettle();
        final messages = tester.getRect(
          find.byKey(const ValueKey('concert_chat_messages')),
        );
        final composer = tester.getRect(find.byType(MessageInputBar));
        expect(messages.left, padding.left);
        expect(messages.right, size.width - padding.right);
        expect(composer.left, messages.left + AppSpacing.x5);
        expect(composer.right, messages.right - AppSpacing.x5);
        expect(
          composer.bottom,
          size.height -
              (keyboard > 0 ? keyboard : padding.bottom) -
              AppInputTokens.concertComposerBottomPadding,
        );
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('짧은 화면에서 공연 채팅 입력 중에도 고정 안내 없이 최신 메시지를 보여 준다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(404, 568)
      ..padding = const FakeViewPadding(top: 32, right: 84, bottom: 34)
      ..viewPadding = const FakeViewPadding(top: 32, right: 84, bottom: 34);
    addTearDown(tester.view.reset);

    final api = ChatApiStub()
      ..reply(_detail, _concert(canWrite: true))
      ..reply(_history, chatPageJson([9]));
    await _mount(tester, api);
    await tester.enterText(find.byType(TextField), '확인해 주세요');

    tester.view
      ..padding = const FakeViewPadding(top: 32, right: 84)
      ..viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();

    final list = find.byKey(const ValueKey('concert_chat_messages'));
    expect(_sendButton.hitTestable(), findsOneWidget);
    expect(
      tester.getRect(find.byType(MessageInputBar)).bottom,
      lessThanOrEqualTo(568 - 320),
    );
    final latest = find.byKey(const ValueKey('concert_message_9'));
    final text = find.text(tester.widget<MessageBubble>(latest).message);
    expect(
      tester.getRect(text).top,
      greaterThanOrEqualTo(tester.getRect(list).top),
    );
    expect(
      tester.getRect(text).bottom,
      lessThanOrEqualTo(tester.getRect(list).bottom),
    );
    expect(find.byType(AppNotice), findsNothing);

    tester.view
      ..viewInsets = FakeViewPadding.zero
      ..padding = tester.view.viewPadding;
    await tester.pumpAndSettle();
    expect(find.byType(AppNotice), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isNotEmpty,
    );
  });

  testWidgets('작은 화면에서 큰 글자와 키보드로도 전송 오류에 접근한다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
      top: 44,
    );
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final bands = [
      for (var id = 1; id <= 6; id++) {'bandId': id, 'name': '공연 밴드 $id'},
    ];
    final api = ChatApiStub()
      ..reply(_detail, {
        ..._concert(canWrite: true),
        'participantBands': bands,
        'myBandIds': List.generate(bands.length, (index) => index + 1),
      })
      ..reply(_history, chatPageJson([]))
      ..fail(_send, 500, 'COMMON_999');
    await _mount(tester, api);
    const draft = '리허설을 시작할게요';
    await tester.enterText(find.byType(TextField), draft);
    tester.view.viewInsets = const FakeViewPadding(bottom: 216);
    await tester.pumpAndSettle();
    final composerBounds = tester.getRect(find.byType(MessageInputBar));
    expect(composerBounds.height, greaterThanOrEqualTo(47));
    expect(composerBounds.bottom, lessThanOrEqualTo(568 - 216));
    await tester.tap(_sendButton.hitTestable());
    await tester.pumpAndSettle();
    expect(api.requestsTo(_send).single.data, {'content': draft});

    final controls = find.byKey(const ValueKey('concert_chat_controls'));

    final error = find.byKey(const ValueKey('concert_chat_send_error'));
    await tester.ensureVisible(error);
    await tester.pump();
    expect(tester.getRect(controls).overlaps(tester.getRect(error)), isTrue);
    expect(_sendButton.hitTestable(), findsOneWidget);
    expect(tester.getRect(find.byType(MessageInputBar)), composerBounds);
    expect(tester.takeException(), isNull);
  });

  testWidgets('권한 재조회에 실패하고 메시지가 더 와도 다시 시도해 대화를 복구한다', (tester) async {
    final api = ChatApiStub()
      ..reply(_detail, _concert(canWrite: true))
      ..reply(_history, chatPageJson([10]))
      ..reply(_read, null);
    final socket = await _mount(tester, api);
    socket.open();
    await tester.pumpAndSettle();
    api.fail(_detail, 500, 'COMMON_999');
    socket.push('/topic/chat-rooms/3', {
      ...chatMessageJson(11, systemType: 'LEADER_CHANGED'),
      'subjectBandId': 5,
    });
    await tester.pumpAndSettle();
    final retry = find.byKey(const ValueKey('concert_chat_retry'));
    expect(retry, findsOneWidget);
    socket.push('/topic/chat-rooms/3', chatMessageJson(12));
    await tester.pumpAndSettle();
    expect(retry, findsOneWidget);

    api
      ..reply(_detail, _concert())
      ..reply(_history, chatPageJson([12, 10]));
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.text('메시지 12'), findsOneWidget);
    expect(retry, findsNothing);
    expect(find.byType(MessageInputBar), findsNothing);
  });

  testWidgets('대표자 변경 수신 후 밴드와 새 대표자를 표시하고 새 권한으로 입력창을 닫는다', (tester) async {
    const newLeader = '다음대표';
    final api = ChatApiStub()
      ..reply(_detail, _concert(canWrite: true))
      ..reply(_history, chatPageJson([10]))
      ..reply(_read, null);
    final socket = await _mount(tester, api);
    socket.open();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '전송하지 않은 초안');
    final changed = {
      ...chatMessageJson(11, systemType: 'LEADER_CHANGED'),
      'senderBandId': null,
      'subjectUserId': 12,
      'subjectBandId': 5,
      'subjectNickname': newLeader,
    };
    api.reply(_detail, _concert());
    api.reply(_history, {
      'messages': [changed, chatMessageJson(10)],
      'hasNext': false,
    });
    socket.push('/topic/chat-rooms/3', changed);
    await tester.pumpAndSettle();
    final notices = tester.widgetList<SystemMessage>(
      find.byType(SystemMessage),
    );
    expect(
      notices.where(
        (notice) =>
            notice.message.contains('새벽') && notice.message.contains(newLeader),
      ),
      hasLength(1),
    );
    expect(find.byType(MessageInputBar), findsNothing);
    expect(api.requestsTo(_send), isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });
}
