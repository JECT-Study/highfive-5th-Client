import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/chat_room_view.dart';
import 'package:highfive/features/chat/presentation/views/inquiry_chat_view.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_read_boundary.dart';
import 'package:highfive/shared/theme/app_theme.dart';

// 서버와 같은 unreadCount == 0 스냅샷을 전달한다. 읽음 요청은 스냅샷을
// 갱신하지 않아, UI의 관찰 중복 제거와 행별 ID 전달을 독립적으로 검사한다.
class _Repository extends Fake implements ChatRepository {
  _Repository(ChatRoom room) : rooms = {room.id: room};

  final Map<String, ChatRoom> rooms;
  final _updates = StreamController<ChatRoom>.broadcast(sync: true);
  final reads = <(String, String)>[];
  int olderRequests = 0;
  ChatRoom? older;

  @override
  int get roleRevision => 0;

  @override
  Stream<ChatRoom> watchRoom(String roomId) => Stream.multi((sink) {
    final subscription = _updates.stream
        .where((room) => room.id == roomId)
        .listen(sink.addSync);
    sink.addSync(rooms[roomId]!);
    sink.onCancel = subscription.cancel;
  });

  void emit(ChatRoom room) {
    rooms[room.id] = room;
    _updates.add(room);
  }

  @override
  void markRead(String roomId, String throughMessageId) {
    reads.add((roomId, throughMessageId));
  }

  @override
  Future<void> loadOlder(String roomId) async {
    olderRequests++;
    if (older case final snapshot?) {
      older = null;
      emit(snapshot);
    }
  }

  @override
  void dispose() {
    unawaited(_updates.close());
  }
}

ChatMessage _message(int index, {String? text, ChatMessageKind? kind}) =>
    ChatMessage(
      id: 'message-$index',
      authorId: ChatDemoFixture.host.id,
      authorName: ChatDemoFixture.host.name,
      teamId: ChatDemoFixture.host.teamId,
      text: text ?? 'message $index',
      sentAt: DateTime(2026, 12, 1, 12, index),
      kind: kind ?? ChatMessageKind.text,
    );

ChatRoom _room(
  List<ChatMessage> messages, {
  String id = 'inquiry',
  bool hasOlder = false,
  InquiryDecision decision = InquiryDecision.pending,
  String? decisionAfterMessageId,
}) => ChatRoom(
  id: id,
  target: ChatDemoFixture.target,
  kind: ChatRoomKind.inquiry,
  messages: messages,
  access: const ChatRoomAccess(canSend: true, canDecide: false),
  viewer: ChatViewer(teamIds: {ChatDemoFixture.applicant.teamId}),
  hasOlder: hasOlder,
  decision: decision,
  decisionAfterMessageId: decisionAfterMessageId,
);

Future<void> _show(
  WidgetTester tester,
  _Repository repository, {
  ValueNotifier<String>? roomId,
  ValueNotifier<bool>? active,
  GlobalKey<NavigatorState>? navigator,
  bool inquiry = false,
}) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [chatRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        navigatorKey: navigator,
        home: Builder(
          builder: (context) {
            Widget view(String id) => inquiry
                ? InquiryChatView(
                    roomId: id,
                    onBack: () {},
                    onBrowseRecruitments: () {},
                  )
                : ChatRoomView(
                    roomId: id,
                    onBack: () {},
                    onMore: () => showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                        actions: [
                          TextButton(
                            key: const ValueKey('close_overlay'),
                            onPressed: () => Navigator.pop(context),
                            child: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                  );
            final child = roomId == null
                ? view(repository.rooms.keys.first)
                : ValueListenableBuilder(
                    valueListenable: roomId,
                    builder: (_, id, _) => view(id),
                  );
            return active == null
                ? child
                : ValueListenableBuilder(
                    valueListenable: active,
                    builder: (_, enabled, child) =>
                        TickerMode(enabled: enabled, child: child!),
                    child: child,
                  );
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

ScrollController _scroll(WidgetTester tester) => tester
    .widget<ListView>(find.byKey(const ValueKey('chat_messages')))
    .controller!;

Set<String> _readIds(_Repository repository) =>
    repository.reads.map((read) => read.$2).toSet();

void main() {
  testWidgets('초기 배치에서 완전히 보인 행만 각각 보고하고 idle에는 반복하지 않는다', (tester) async {
    final repository = _Repository(_room(List.generate(40, _message)));
    addTearDown(repository.dispose);
    await _show(tester, repository);
    final boundary = tester.widget<ChatReadBoundary>(
      find.byType(ChatReadBoundary),
    );
    final clip = tester.getRect(find.byType(ChatReadBoundary));
    final visible = <String>{};
    var clippedRows = 0;
    for (final entry in boundary.observedRows!.entries) {
      final context = entry.value.currentContext;
      if (context == null) continue;
      final box = context.findRenderObject()! as RenderBox;
      final bounds = box.localToGlobal(Offset.zero) & box.size;
      if (clip.contains(bounds.topLeft) &&
          bounds.bottom <= clip.bottom &&
          bounds.right <= clip.right) {
        visible.add(entry.key);
      } else if (clip.overlaps(bounds)) {
        clippedRows++;
        expect(_readIds(repository), isNot(contains(entry.key)));
      }
    }
    expect(clippedRows, greaterThan(0));
    expect(visible, contains('message-39'));
    expect(_readIds(repository), visible);
    expect(_readIds(repository), isNot(contains('message-0')));
    final reads = List.of(repository.reads);
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump();
    }
    expect(repository.reads, reads);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('실제 스크롤로 과거 페이지를 불러온 뒤 보인 과거 행을 관찰한다', (tester) async {
    final latest = List.generate(20, (i) => _message(i + 20));
    final all = List.generate(40, _message);
    final repository = _Repository(_room(latest, hasOlder: true))
      ..older = _room(all);
    addTearDown(repository.dispose);
    await _show(tester, repository);
    expect(repository.olderRequests, 0);
    expect(_readIds(repository), isNot(contains('message-20')));
    for (var drag = 0; drag < 12 && repository.olderRequests == 0; drag++) {
      await tester.drag(
        find.byKey(const ValueKey('chat_messages')),
        const Offset(0, 300),
      );
      await tester.pumpAndSettle();
    }
    expect(repository.olderRequests, 1);
    expect(_readIds(repository), isNot(contains('message-0')));
    _scroll(tester).jumpTo(_scroll(tester).position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(_readIds(repository), contains('message-0'));
    expect(repository.reads.length, _readIds(repository).length);
  });

  testWidgets('과거를 보는 동안 추가된 최신 메시지는 최신 위치로 돌아온 뒤 보고한다', (tester) async {
    final messages = List.generate(40, _message);
    final repository = _Repository(_room(messages));
    addTearDown(repository.dispose);
    await _show(tester, repository);
    _scroll(tester).jumpTo(_scroll(tester).position.maxScrollExtent);
    await tester.pumpAndSettle();
    repository.emit(_room([...messages, _message(40)]));
    await tester.pumpAndSettle();
    expect(_readIds(repository), isNot(contains('message-40')));
    _scroll(tester).jumpTo(0);
    await tester.pumpAndSettle();
    expect(_readIds(repository), contains('message-40'));
  });

  testWidgets('실제 더보기 overlay가 덮은 동안은 멈추고 닫기 탭 후 다시 관찰한다', (tester) async {
    final repository = _Repository(_room([_message(0)]));
    addTearDown(repository.dispose);
    await _show(tester, repository);
    await tester.tap(find.byTooltip('더보기'));
    await tester.pumpAndSettle();
    repository.emit(_room([_message(0), _message(1)]));
    await tester.pumpAndSettle();
    expect(_readIds(repository), {'message-0'});
    await tester.tap(find.byKey(const ValueKey('close_overlay')));
    await tester.pumpAndSettle();
    expect(_readIds(repository), {'message-0', 'message-1'});
  });

  testWidgets('탭 활성화와 resumed 복귀 때 zero unread 스냅샷도 관찰한다', (tester) async {
    final active = ValueNotifier(false);
    addTearDown(active.dispose);
    final repository = _Repository(_room([_message(0)]));
    addTearDown(repository.dispose);
    await _show(tester, repository, active: active);
    expect(repository.reads, isEmpty);
    active.value = true;
    await tester.pumpAndSettle();
    expect(_readIds(repository), {'message-0'});
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    repository.emit(_room([_message(0), _message(1)]));
    await tester.pumpAndSettle();
    expect(_readIds(repository), {'message-0'});
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(_readIds(repository), {'message-0', 'message-1'});
  });

  testWidgets('방을 바꾸면 동일 메시지 ID라도 새 방의 관찰로 보고한다', (tester) async {
    final roomId = ValueNotifier('first');
    addTearDown(roomId.dispose);
    final repository = _Repository(_room([_message(0)], id: 'first'));
    repository.rooms['second'] = _room([_message(0)], id: 'second');
    addTearDown(repository.dispose);
    await _show(tester, repository, roomId: roomId);
    expect(repository.reads, [('first', 'message-0')]);
    roomId.value = 'second';
    await tester.pumpAndSettle();
    expect(repository.reads, [('first', 'message-0'), ('second', 'message-0')]);
  });

  testWidgets('배치 후 저장소가 교체되면 이전 세션의 행을 보고하지 않는다', (tester) async {
    final active = ValueNotifier(false);
    addTearDown(active.dispose);
    final first = _Repository(_room([_message(0)]));
    final second = _Repository(_room([_message(1)]));
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await _show(tester, first, active: active);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ChatRoomView)),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      container.updateOverrides([
        chatRepositoryProvider.overrideWithValue(second),
      ]);
    });
    active.value = true;
    await tester.pump();
    expect(first.reads, isEmpty);
    expect(second.reads, isEmpty);
    await tester.pumpAndSettle();
    expect(first.reads, isEmpty);
    expect(second.reads, [('inquiry', 'message-1')]);
  });

  testWidgets('배치 후 스냅샷이 교체되면 이전 레이아웃 ID를 보고하지 않는다', (tester) async {
    final active = ValueNotifier(false);
    addTearDown(active.dispose);
    final repository = _Repository(_room([_message(0)]));
    addTearDown(repository.dispose);
    await _show(tester, repository, active: active);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      repository.emit(_room([_message(1)]));
    });
    active.value = true;
    await tester.pump();
    expect(repository.reads, isEmpty);
    await tester.pumpAndSettle();
    expect(repository.reads, [('inquiry', 'message-1')]);
  });

  testWidgets('REJECTED는 0 크기 placeholder 대신 실제 결과 카드가 보였을 때 보고한다', (
    tester,
  ) async {
    final rejection = _message(0, kind: ChatMessageKind.rejection);
    final messages = [rejection, ...List.generate(30, (i) => _message(i + 1))];
    final repository = _Repository(
      _room(
        messages,
        decision: InquiryDecision.rejected,
        decisionAfterMessageId: rejection.id,
      ),
    );
    addTearDown(repository.dispose);
    await _show(tester, repository, inquiry: true);
    expect(_readIds(repository), isNot(contains(rejection.id)));
    _scroll(tester).jumpTo(_scroll(tester).position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(_readIds(repository), contains(rejection.id));
  });

  testWidgets('ID 없는 결과 카드와 0 크기 거절 placeholder는 보고하지 않는다', (tester) async {
    final repository = _Repository(
      _room([
        _message(0, kind: ChatMessageKind.rejection),
      ], decision: InquiryDecision.rejected),
    );
    addTearDown(repository.dispose);
    await _show(tester, repository, inquiry: true);
    expect(repository.reads, isEmpty);
  });

  testWidgets('보이는 SYSTEM 행도 텍스트 메시지와 별도로 보고한다', (tester) async {
    final repository = _Repository(
      _room([_message(0), _message(1, kind: ChatMessageKind.invitation)]),
    );
    addTearDown(repository.dispose);
    await _show(tester, repository);
    expect(_readIds(repository), {'message-0', 'message-1'});
    expect(repository.reads.length, 2);
  });

  testWidgets('화면보다 긴 행은 점프로 건너뛴 구간을 읽었다고 처리하지 않는다', (tester) async {
    final repository = _Repository(
      _room([_message(0, text: List.filled(140, 'long content').join('\n'))]),
    );
    addTearDown(repository.dispose);
    await _show(tester, repository);
    expect(repository.reads, isEmpty);
    final scroll = _scroll(tester);
    final max = scroll.position.maxScrollExtent;
    scroll.jumpTo(max);
    await tester.pumpAndSettle();
    expect(repository.reads, isEmpty);
    // 한 viewport보다 작은 간격으로 모든 중간 구간을 실제 배치한다.
    final step = scroll.position.viewportDimension / 2;
    for (var offset = max - step; offset > 0; offset -= step) {
      scroll.jumpTo(offset);
      await tester.pumpAndSettle();
    }
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(repository.reads, [('inquiry', 'message-0')]);
  });
}
