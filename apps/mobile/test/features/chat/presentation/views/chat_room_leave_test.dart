import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/providers/chat_room_alerts.dart';
import 'package:highfive/features/chat/presentation/views/chat_room_view.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_status.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/message/chat_top_bar.dart';

class _RoomAlerts extends ChatRoomAlerts {
  @override
  Future<Set<String>> build() async => {};

  @override
  Future<void> setMuted(Set<String> roomIds, bool muted) async {
    final previous = state.requireValue;
    state = AsyncData(
      muted ? previous.union(roomIds) : previous.difference(roomIds),
    );
  }
}

class _RoomRepository extends Fake implements ChatRepository {
  final leaves = <String>[];
  var canLeave = true;
  Completer<void> response = Completer<void>();

  @override
  int get roleRevision => 0;

  @override
  Stream<ChatRoom> watchRoom(String roomId) => Stream.value(
    ChatRoom(
      id: roomId,
      target: ChatDemoFixture.target,
      kind: ChatRoomKind.inquiry,
      messages: const [],
      access: ChatRoomAccess(
        canSend: false,
        canDecide: false,
        canLeave: canLeave,
      ),
      viewer: const ChatViewer(teamIds: {'2'}),
    ),
  );

  @override
  Future<void> leaveRoom(String roomId) {
    leaves.add(roomId);
    return response.future;
  }
}

Future<void> _pump(
  WidgetTester tester,
  ProviderContainer container,
  void Function() onBack, {
  String roomId = '1',
  VoidCallback? onLeft,
}) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: ChatRoomView(roomId: roomId, onBack: onBack, onLeft: onLeft),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openConfirmation(WidgetTester tester) async {
  final topBar = tester.widget<ChatTopBar>(find.byType(ChatTopBar));
  expect(topBar.showMore, isTrue);
  await tester.tap(find.byTooltip(topBar.moreTooltip));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('chat_room_menu_leave')));
  await tester.pumpAndSettle();
  expect(find.byType(AppDialog), findsOneWidget);
}

Future<void> _respond(WidgetTester tester, {required bool confirm}) async {
  final buttons = find.descendant(
    of: find.byType(AppDialog),
    matching: find.byType(AppButton),
  );
  await tester.tap(confirm ? buttons.last : buttons.first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('방별 알림을 바꿀 수 있고 차단은 비활성 상태로 표시한다', (tester) async {
    final repository = _RoomRepository();
    final container = ProviderContainer(
      overrides: [
        chatRepositoryProvider.overrideWithValue(repository),
        chatRoomAlertsProvider.overrideWith(_RoomAlerts.new),
      ],
    );
    addTearDown(container.dispose);
    await _pump(tester, container, () {});
    Future<void> menu() async {
      await tester.tap(find.byTooltip('더보기'));
      await tester.pumpAndSettle();
    }

    final toggle = find.byKey(const ValueKey('chat_room_menu_alerts'));
    await menu();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(container.read(chatRoomAlertsProvider).requireValue, {'1'});
    await menu();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(container.read(chatRoomAlertsProvider).requireValue, isEmpty);
    await menu();
    final block = find.byKey(const ValueKey('chat_room_menu_block'));
    expect(
      tester.getSemantics(block),
      isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
    );
    await tester.tap(block);
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsNothing);
    expect(find.byKey(const ValueKey('chat_room_menu_report')), findsOneWidget);
    expect(repository.leaves, isEmpty);
  });

  testWidgets('나가기 취소는 요청하지 않고, 실패 후 재시도 성공 시에만 방을 닫는다', (tester) async {
    final repository = _RoomRepository();
    final container = ProviderContainer(
      overrides: [chatRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    var backs = 0;
    await _pump(tester, container, () => backs++);

    await _openConfirmation(tester);
    await _respond(tester, confirm: false);
    expect(repository.leaves, isEmpty);

    await _openConfirmation(tester);
    await _respond(tester, confirm: true);
    expect(repository.leaves, ['1']);
    expect(backs, 0);
    expect(tester.widget<ChatTopBar>(find.byType(ChatTopBar)).onMore, isNull);

    repository.response.completeError(const ChatException(ChatFailure.offline));
    await tester.pumpAndSettle();
    expect(backs, 0);
    repository.response = Completer<void>();
    final retry = find.descendant(
      of: find.byType(ChatStatus),
      matching: find.byType(AppButton),
    );
    await tester.tap(retry);
    await tester.pumpAndSettle();
    await _respond(tester, confirm: true);
    repository.response.complete();
    await tester.pumpAndSettle();
    expect(repository.leaves, ['1', '1']);
    expect(backs, 1);
  });

  testWidgets('방 나가기 권한을 잃어도 더보기는 열리며 열어 둔 확인창으로 나갈 수 없다', (tester) async {
    final repository = _RoomRepository();
    final container = ProviderContainer(
      overrides: [chatRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    await _pump(tester, container, () {});
    await _openConfirmation(tester);
    repository.canLeave = false;
    container.invalidate(chatRoomProvider('1'));
    await tester.pumpAndSettle();
    await _respond(tester, confirm: true);
    await tester.tap(find.byTooltip('더보기'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chat_room_menu_leave')), findsNothing);
    expect(find.byKey(const ValueKey('chat_room_menu_report')), findsOneWidget);
    expect(repository.leaves, isEmpty);
  });

  testWidgets('나가기 성공은 일반 뒤로 가기와 구별해 메시지함으로 이동한다', (tester) async {
    final repository = _RoomRepository();
    final container = ProviderContainer(
      overrides: [chatRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    var backs = 0;
    var leaves = 0;
    await _pump(tester, container, () => backs++, onLeft: () => leaves++);
    await _openConfirmation(tester);
    await _respond(tester, confirm: true);
    repository.response.complete();
    await tester.pumpAndSettle();
    expect(leaves, 1);
    expect(backs, 0);
  });

  testWidgets('확인창이 열린 사이 세션이 바뀌면 어떤 계정의 방도 숨기지 않는다', (tester) async {
    final previous = _RoomRepository();
    final next = _RoomRepository();
    final container = ProviderContainer(
      overrides: [chatRepositoryProvider.overrideWithValue(previous)],
    );
    addTearDown(container.dispose);
    var backs = 0;
    await _pump(tester, container, () => backs++);
    await _openConfirmation(tester);
    container.updateOverrides([chatRepositoryProvider.overrideWithValue(next)]);
    await tester.pumpAndSettle();
    await _respond(tester, confirm: true);
    expect(previous.leaves, isEmpty);
    expect(next.leaves, isEmpty);
    expect(backs, 0);
  });

  testWidgets('이전 방 나가기의 늦은 성공은 현재 방을 닫지 않는다', (tester) async {
    final repository = _RoomRepository();
    final container = ProviderContainer(
      overrides: [chatRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    var backs = 0;
    await _pump(tester, container, () => backs++);
    await _openConfirmation(tester);
    await _respond(tester, confirm: true);
    await _pump(tester, container, () => backs++, roomId: '2');
    repository.response.complete();
    await tester.pumpAndSettle();
    expect(repository.leaves, ['1']);
    expect(backs, 0);
  });
}
