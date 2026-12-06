import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/models/chat_inbox_item.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/chat_room_summary.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/chat_list_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/message/inquiry_list_item.dart';
import 'package:highfive/shared/widgets/message/message_swipe_row.dart';

class _ConcertInbox extends Fake implements ChatRepository {
  final updates = StreamController<List<ChatRoomSummary>>.broadcast();
  final leaveRequests = <String>[];
  var canLeave = true;

  ChatRoomSummary get room => ChatRoomSummary(
    id: '42',
    kind: ChatRoomKind.performance,
    name: '합동 공연',
    subtitle: '',
    canLeave: canLeave,
  );

  @override
  Stream<List<ChatRoomSummary>> inbox({
    ChatInboxTab tab = ChatInboxTab.all,
  }) async* {
    yield [room];
    yield* updates.stream;
  }

  @override
  Future<void> leaveRoom(String roomId) async {
    leaveRequests.add(roomId);
    canLeave = false;
    updates.add([room]);
    throw const ChatException(ChatFailure.concertNotEnded);
  }
}

Future<_ConcertInbox> _openInbox(WidgetTester tester) async {
  final repository = _ConcertInbox();
  addTearDown(repository.updates.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [chatRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: ChatListView(onOpenRoom: (_) {}),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

Future<void> _openLeave(WidgetTester tester) async {
  final row = find.byType(MessageSwipeRow);
  if (!tester.widget<MessageSwipeRow>(row).revealed) {
    await tester.fling(row, const Offset(-220, 0), 1100);
    await tester.pumpAndSettle();
  }
  final action = tester.widget<MessageSwipeRow>(row);
  expect(action.revealed, isTrue);
  await tester.tap(
    find.descendant(of: row, matching: find.text(action.actionLabel)),
  );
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
  testWidgets('나가기를 취소하면 요청하지 않고 서버가 거절해 권한이 바뀌면 방은 두고 동작을 숨긴다', (
    tester,
  ) async {
    final repository = await _openInbox(tester);
    await _openLeave(tester);
    await _respond(tester, confirm: false);
    expect(repository.leaveRequests, isEmpty);

    await _openLeave(tester);
    await _respond(tester, confirm: true);
    expect(repository.leaveRequests, [repository.room.id]);
    expect(find.byType(MessageSwipeRow), findsNothing);
    expect(
      tester.widget<InquiryListItem>(find.byType(InquiryListItem)).name,
      repository.room.name,
    );
  });

  testWidgets('확인창을 열고 있는 동안 권한을 잃으면 나가기를 보내지 않는다', (tester) async {
    final repository = await _openInbox(tester);
    await _openLeave(tester);
    repository.canLeave = false;
    repository.updates.add([repository.room]);
    await tester.pumpAndSettle();
    await _respond(tester, confirm: true);
    expect(repository.leaveRequests, isEmpty);
    expect(find.byType(MessageSwipeRow), findsNothing);
    expect(find.byType(InquiryListItem), findsOneWidget);
  });
}
