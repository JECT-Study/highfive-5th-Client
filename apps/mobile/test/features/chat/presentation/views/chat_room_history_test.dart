import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/models/chat_inbox_item.dart';
import 'package:highfive/features/chat/models/chat_report_reason.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/chat_room_summary.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/chat_room_view.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_date_separator.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/message/message_bubble.dart';
import 'package:highfive/shared/widgets/message/system_message.dart';

const _target = InquiryTarget(
  postId: '11',
  concertId: '7',
  title: 'Loud Sunday',
  details: [],
  host: InquiryTeam(id: '3', name: '오프비트'),
  applicant: InquiryTeam(id: '2', name: '소음공장'),
);

ChatMessage _message(
  int id, {
  String teamId = '3',
  ChatMessageKind kind = ChatMessageKind.text,
  DateTime? sentAt,
}) => ChatMessage(
  id: '$id',
  authorId: teamId,
  authorName: '밴드$teamId 대표',
  teamId: teamId,
  text: '메시지 $id',
  sentAt: sentAt ?? DateTime(2026, 11, 29, 14),
  kind: kind,
);

ChatRoom _room(
  List<ChatMessage> messages, {
  bool hasOlder = false,
  bool canSend = true,
  InquiryDecision decision = InquiryDecision.pending,
  String? decisionAfterMessageId,
}) => ChatRoom(
  id: '3',
  target: _target,
  kind: ChatRoomKind.inquiry,
  messages: messages,
  access: ChatRoomAccess(canSend: canSend, canDecide: false),
  decision: decision,
  decisionAfterMessageId: decisionAfterMessageId,
  viewer: const ChatViewer(teamIds: {'2'}),
  hasOlder: hasOlder,
);

/// 서버처럼 최신 쪽만 먼저 주고, 이전 메시지는 테스트가 풀어 줄 때 준다.
class _PagedRepository implements ChatRepository {
  _PagedRepository(this.room);

  ChatRoom room;
  final _sinks = <MultiStreamController<ChatRoom>>{};
  int loads = 0;

  /// [loadOlder]가 기다리는 결과.
  final older = Completer<ChatRoom>();

  /// 넣어 두면 [loadOlder]가 이 오류로 실패한다.
  ChatException? failure;

  @override
  int get roleRevision => 0;

  @override
  Stream<ChatRoom> watchRoom(String roomId) => Stream.multi((sink) {
    _sinks.add(sink);
    sink.onCancel = () => _sinks.remove(sink);
    sink.add(room);
  });

  @override
  Future<void> loadOlder(String roomId) async {
    loads++;
    if (failure case final error?) throw error;
    room = await older.future;
    for (final sink in _sinks.toList()) {
      sink.add(room);
    }
  }

  @override
  Future<String> createInquiry({
    required String recruitPostId,
    required String bandId,
  }) => throw UnimplementedError();
  @override
  Stream<List<ChatRoomSummary>> inbox({ChatInboxTab tab = ChatInboxTab.all}) =>
      const Stream.empty();
  @override
  Future<void> leaveRoom(String roomId) => throw UnimplementedError();
  @override
  Future<void> send(String roomId, String text, {String? bandId}) =>
      throw UnimplementedError();
  @override
  void markRead(String roomId, String throughMessageId) {}
  @override
  Future<ChatRoom> decideInquiry(String roomId, InquiryDecision decision) =>
      throw UnimplementedError();
  @override
  Future<ConcertMembershipGrant?> membershipGrant(String roomId) async => null;
  @override
  Future<void> report(
    String roomId,
    ChatReportReason reason, {
    String? detail,
  }) => throw UnimplementedError();
  @override
  Future<void> block(String roomId) => throw UnimplementedError();

  @override
  Future<void> setMuted(String roomId, bool muted) =>
      throw UnimplementedError();
  @override
  void dispose() {}
}

Future<void> _pump(
  WidgetTester tester,
  ChatRepository repository, {
  Widget Function(BuildContext, ChatRoom)? resultBuilder,
}) async {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [chatRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: ChatRoomView(
          roomId: '3',
          onBack: () {},
          resultBuilder: resultBuilder,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _scrollToOldest(WidgetTester tester) async {
  await tester.drag(
    find.byKey(const ValueKey('chat_messages')),
    const Offset(0, 20000),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('날짜가 바뀐 첫 메시지 위에만 그 날짜를 보인다', (tester) async {
    final lateNight = DateTime(2026, 12, 31, 23, 59);
    final nextYear = DateTime(2027, 1, 1, 0, 1);
    await _pump(
      tester,
      _PagedRepository(
        _room([
          _message(1, sentAt: lateNight),
          _message(2, sentAt: nextYear),
          _message(3, sentAt: nextYear),
        ]),
      ),
    );
    final dates = find.byType(ChatDateSeparator);
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    final first = find.ancestor(
      of: find.text('2026년 12월 31일 목요일'),
      matching: dates,
    );
    final second = find.ancestor(
      of: find.text('2027년 1월 1일 금요일'),
      matching: dates,
    );
    expect(dates, findsNWidgets(2));
    expect(top(first), lessThan(top(find.text('메시지 1'))));
    expect(top(second), greaterThan(top(find.text('메시지 1'))));
    expect(top(second), lessThan(top(find.text('메시지 2'))));
  });

  testWidgets('최신 위치에서는 더 부르지 않고, 맨 위까지 올리면 이전 메시지를 한 번만 불러온다', (tester) async {
    final repository = _PagedRepository(
      _room([for (var id = 31; id <= 60; id++) _message(id)], hasOlder: true),
    );
    await _pump(tester, repository);
    expect(repository.loads, 0);

    await _scrollToOldest(tester);

    // 불러오는 동안 스크롤이 더 와도 다시 부르지 않고, 아직 대화의 시작이 아니다.
    expect(repository.loads, 1);
    expect(find.text('메시지 31'), findsOneWidget);
    expect(find.byType(SystemMessage), findsNothing);
    repository.older.complete(
      _room([for (var id = 1; id <= 60; id++) _message(id)]),
    );
    await tester.pumpAndSettle();
    // 위에 붙여도 보던 위치는 그대로다.
    expect(find.text('메시지 31'), findsOneWidget);

    await _scrollToOldest(tester);

    expect(find.text('메시지 1'), findsOneWidget);
    expect(find.byType(SystemMessage), findsOneWidget);
    expect(repository.loads, 1);
  });

  testWidgets('받은 쪽이 화면을 다 채우지 못하면 스크롤 없이 이어서 불러온다', (tester) async {
    final repository = _PagedRepository(
      _room([_message(2), _message(3)], hasOlder: true),
    );
    await _pump(tester, repository);

    expect(repository.loads, 1);
    repository.older.complete(_room([_message(1), _message(2), _message(3)]));
    await tester.pumpAndSettle();

    expect(find.byType(MessageBubble), findsNWidgets(3));
    expect(find.byType(SystemMessage), findsOneWidget);
    expect(repository.loads, 1);
  });

  testWidgets('이전 메시지를 못 불러오면 저절로 반복하지 않고 다시 시도로만 다시 부른다', (tester) async {
    final repository = _PagedRepository(_room([_message(2)], hasOlder: true))
      ..failure = const ChatException(ChatFailure.offline);
    await _pump(tester, repository);

    expect(repository.loads, 1);
    final retry = find.descendant(
      of: find.byKey(const ValueKey('chat_older_error')),
      matching: find.byType(AppButton),
    );
    expect(retry, findsOneWidget);
    repository
      ..failure = null
      ..older.complete(_room([_message(1), _message(2)]));

    await tester.tap(retry);
    await tester.pumpAndSettle();

    expect(repository.loads, 2);
    expect(find.byKey(const ValueKey('chat_older_error')), findsNothing);
    expect(find.byType(MessageBubble), findsNWidgets(2));
  });

  testWidgets('거절 시스템 메시지는 줄로 그리지 않고 그 자리에 결과를 둔다', (tester) async {
    final repository = _PagedRepository(
      _room(
        [_message(1), _message(2, kind: ChatMessageKind.rejection)],
        decision: InquiryDecision.rejected,
        decisionAfterMessageId: '2',
      ),
    );
    await _pump(
      tester,
      repository,
      resultBuilder: (_, _) =>
          const SizedBox(key: ValueKey('result'), height: 40),
    );

    expect(find.byKey(const ValueKey('result')), findsOneWidget);
    // 대화 시작 안내 하나만 시스템 줄이다.
    expect(find.byType(SystemMessage), findsOneWidget);
    expect(find.byType(MessageBubble), findsOneWidget);
  });

  testWidgets('쓸 수 없는 팀원에게는 내 밴드 메시지를 내 쪽에 두고 보낸 사람을 보여 준다', (tester) async {
    final repository = _PagedRepository(
      _room([_message(1), _message(2, teamId: '2')], canSend: false),
    );
    await _pump(tester, repository);

    final bubbles = {
      for (final bubble in tester.widgetList<MessageBubble>(
        find.byType(MessageBubble),
      ))
        bubble.message: bubble,
    };
    expect(bubbles['메시지 1']!.direction, MessageBubbleDirection.received);
    expect(bubbles['메시지 1']!.senderName, '밴드3 대표');
    expect(bubbles['메시지 2']!.direction, MessageBubbleDirection.sent);
  });
}
