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

const _ongoing = 'ongoing';
const _first = 'first';
const _second = 'second';

class _Inbox extends Fake implements ChatRepository {
  _Inbox() {
    addTearDown(changes.close);
  }

  final changes = StreamController<void>.broadcast();
  final visible = {_first, _second, _ongoing};
  final muted = <String>{};
  final requests = <String>[];
  final muteRequests = <(String, bool)>[];
  final fail = <String>{};

  List<ChatRoomSummary> get _rooms => [
    for (final id in visible)
      ChatRoomSummary(
        id: id,
        name: id,
        subtitle: '',
        kind: id == _ongoing ? ChatRoomKind.performance : ChatRoomKind.inquiry,
        direction: id == _ongoing ? null : ChatInquiryDirection.sent,
        canLeave: id != _ongoing,
        muted: muted.contains(id),
      ),
  ];

  @override
  Stream<List<ChatRoomSummary>> inbox({ChatInboxTab tab = ChatInboxTab.all}) =>
      Stream<List<ChatRoomSummary>>.multi((sink) {
        sink.add(_rooms);
        final subscription = changes.stream.listen((_) => sink.add(_rooms));
        sink.onCancel = subscription.cancel;
      });

  @override
  Future<void> leaveRoom(String roomId) async {
    requests.add(roomId);
    if (fail.contains(roomId)) throw const ChatException(ChatFailure.offline);
    visible.remove(roomId);
    changes.add(null);
  }

  @override
  Future<void> setMuted(String roomId, bool value) async {
    muteRequests.add((roomId, value));
    if (fail.contains(roomId)) throw const ChatException(ChatFailure.offline);
    value ? muted.add(roomId) : muted.remove(roomId);
    changes.add(null);
  }
}

Future<void> _show(WidgetTester tester, _Inbox inbox) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [chatRepositoryProvider.overrideWithValue(inbox)],
      child: MaterialApp(
        theme: AppTheme.concertDark,
        home: ChatListView(onOpenRoom: (_) => fail('편집에서 채팅방으로 이동했습니다.')),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _byKey(String key) => find.byKey(ValueKey(key));

Finder _row(String roomId) => _byKey('chat_inbox_room_$roomId');

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(_byKey(key));
  await tester.pumpAndSettle();
}

Future<void> _edit(WidgetTester tester, String action) async {
  await _tap(tester, 'chat_inbox_more');
  await _tap(tester, action);
}

Future<void> _answer(WidgetTester tester, {required bool confirm}) async {
  final actions = find.descendant(
    of: find.byType(AppDialog),
    matching: find.byType(AppButton),
  );
  await tester.tap(confirm ? actions.last : actions.first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('편집에서는 나갈 수 있는 방만 선택하고, 확인한 방만 한 번씩 숨긴다', (tester) async {
    final inbox = _Inbox();
    await _show(tester, inbox);
    await _edit(tester, 'chat_inbox_edit');

    expect(tester.widget<InquiryListItem>(_row(_ongoing)).onTap, isNull);
    expect(
      tester.widget<InquiryListItem>(_row(_ongoing)).onCheckedChanged,
      isNull,
    );
    await _tap(tester, 'chat_inbox_room_$_first');
    await _tap(tester, 'chat_inbox_room_$_second');
    await _tap(tester, 'chat_inbox_leave_selected');
    await _answer(tester, confirm: false);

    expect(inbox.requests, isEmpty);
    expect(tester.widget<InquiryListItem>(_row(_first)).checked, isTrue);
    await _tap(tester, 'chat_inbox_leave_selected');
    await _answer(tester, confirm: true);

    expect(inbox.requests, unorderedEquals([_first, _second]));
    expect(_row(_first), findsNothing);
    expect(_row(_second), findsNothing);
    expect(
      tester.widget<InquiryListItem>(_row(_ongoing)).showCheckbox,
      isFalse,
    );
  });

  testWidgets('일부 나가기 요청의 결과를 못 받으면 목록을 재조회하고 남은 방만 다시 선택한다', (tester) async {
    final inbox = _Inbox()..fail.add(_second);
    await _show(tester, inbox);
    await _edit(tester, 'chat_inbox_edit');
    await _tap(tester, 'chat_inbox_room_$_first');
    await _tap(tester, 'chat_inbox_room_$_second');
    await _tap(tester, 'chat_inbox_leave_selected');
    await _answer(tester, confirm: true);

    expect(inbox.requests, unorderedEquals([_first, _second]));
    expect(_row(_first), findsNothing);
    expect(tester.widget<InquiryListItem>(_row(_second)).checked, isTrue);

    inbox.fail.clear();
    await _tap(tester, 'chat_inbox_leave_selected');
    await _answer(tester, confirm: true);
    expect(inbox.requests.where((id) => id == _first), hasLength(1));
    expect(inbox.requests.where((id) => id == _second), hasLength(2));
  });

  testWidgets('나가기 확인 중 계정이 바뀌면 같은 방 번호여도 명령을 보내지 않는다', (tester) async {
    final before = _Inbox();
    final after = _Inbox();
    await _show(tester, before);
    await _edit(tester, 'chat_inbox_edit');
    await _tap(tester, 'chat_inbox_room_$_first');
    await _tap(tester, 'chat_inbox_leave_selected');

    await _show(tester, after);
    if (find.byType(AppDialog).evaluate().isNotEmpty) {
      await _answer(tester, confirm: true);
    }

    expect(before.requests, isEmpty);
    expect(after.requests, isEmpty);
    expect(tester.widget<InquiryListItem>(_row(_first)).showCheckbox, isFalse);
  });

  testWidgets('알림이 다른 두 방을 함께 끄고 이미 꺼진 두 방은 함께 켠다', (tester) async {
    final inbox = _Inbox()..muted.add(_ongoing);
    await _show(tester, inbox);
    expect(tester.widget<InquiryListItem>(_row(_ongoing)).muted, isTrue);

    Future<void> selectAndApply() async {
      await _edit(tester, 'chat_inbox_settings');
      for (final id in [_first, _ongoing]) {
        await _tap(tester, 'chat_inbox_room_$id');
      }
      await _tap(tester, 'chat_inbox_toggle_alerts');
    }

    await selectAndApply();
    expect(inbox.muted, {_first, _ongoing});
    expect(tester.widget<InquiryListItem>(_row(_first)).muted, isTrue);
    await selectAndApply();
    expect(inbox.muted, isEmpty);
    expect(
      inbox.muteRequests,
      unorderedEquals([
        (_first, true),
        (_ongoing, true),
        (_first, false),
        (_ongoing, false),
      ]),
    );
    expect(inbox.requests, isEmpty);
  });

  testWidgets('일부 방의 알림을 바꾸지 못하면 남은 방만 선택된 채로 다시 시도하게 한다', (tester) async {
    final inbox = _Inbox()..fail.add(_second);
    await _show(tester, inbox);
    await _edit(tester, 'chat_inbox_settings');
    await _tap(tester, 'chat_inbox_room_$_first');
    await _tap(tester, 'chat_inbox_room_$_second');
    await _tap(tester, 'chat_inbox_toggle_alerts');

    expect(inbox.muted, {_first});
    expect(tester.widget<InquiryListItem>(_row(_first)).checked, isFalse);
    expect(tester.widget<InquiryListItem>(_row(_second)).checked, isTrue);

    inbox.fail.clear();
    await _tap(tester, 'chat_inbox_toggle_alerts');

    expect(inbox.muted, {_first, _second});
    expect(inbox.muteRequests.where((r) => r.$1 == _first), hasLength(1));
  });
}
