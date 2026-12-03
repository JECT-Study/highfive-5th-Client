import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/chat_room_view.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_status.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/message/chat_top_bar.dart';

class _RoomRepository extends Fake implements ChatRepository {
  final leaves = <String>[];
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
      access: const ChatRoomAccess(canSend: false, canDecide: false),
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
}) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: ChatRoomView(roomId: roomId, onBack: onBack),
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
