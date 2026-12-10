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
import 'package:highfive/shared/widgets/message/message_input_bar.dart';

class _Room extends Fake implements ChatRepository {
  _Room({this.blockTarget});

  final ChatBlockTarget? blockTarget;
  final blocks = <String>[];
  final sent = <String>[];
  ChatException? blockFailure;
  ChatException? sendFailure;

  @override
  int get roleRevision => 0;

  @override
  Stream<ChatRoom> watchRoom(String roomId) => Stream.value(
    ChatRoom(
      id: roomId,
      target: ChatDemoFixture.target,
      kind: ChatRoomKind.inquiry,
      messages: const [],
      access: const ChatRoomAccess(canSend: true, canDecide: false),
      viewer: const ChatViewer(teamIds: {'2'}),
      blockTarget: blockTarget,
    ),
  );

  @override
  Future<void> block(String roomId) async {
    blocks.add(roomId);
    if (blockFailure case final error?) throw error;
  }

  @override
  Future<void> send(String roomId, String text, {String? bandId}) async {
    sent.add(text);
    if (sendFailure case final error?) throw error;
  }
}

const _target = ChatBlockTarget(bandName: '오프비트', nickname: '김민수');

Future<void> _pump(
  WidgetTester tester,
  _Room repository, {
  VoidCallback? onLeft,
}) async {
  final container = ProviderContainer(
    overrides: [chatRepositoryProvider.overrideWithValue(repository)],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.concertDark,
        home: ChatRoomView(roomId: '1', onBack: () {}, onLeft: onLeft),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openBlock(WidgetTester tester) async {
  await tester.tap(find.byTooltip('더보기'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('chat_room_menu_block')));
  await tester.pumpAndSettle();
  expect(find.byType(AppDialog), findsOneWidget);
}

Future<void> _answer(WidgetTester tester, {required bool confirm}) async {
  final buttons = find.descendant(
    of: find.byType(AppDialog),
    matching: find.byType(AppButton),
  );
  await tester.tap(confirm ? buttons.last : buttons.first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('차단을 확인하면 서버에 차단하고 방을 나간다', (tester) async {
    final repository = _Room(blockTarget: _target);
    var left = 0;
    await _pump(tester, repository, onLeft: () => left++);

    await _openBlock(tester);
    expect(
      tester.widget<AppDialog>(find.byType(AppDialog)).title,
      allOf(contains(_target.bandName), contains(_target.nickname)),
    );
    await _answer(tester, confirm: true);

    expect(repository.blocks, ['1']);
    expect(left, 1);
  });

  testWidgets('차단을 취소하면 요청하지 않는다', (tester) async {
    final repository = _Room(blockTarget: _target);
    var left = 0;
    await _pump(tester, repository, onLeft: () => left++);

    await _openBlock(tester);
    await _answer(tester, confirm: false);

    expect(repository.blocks, isEmpty);
    expect(left, 0);
  });

  testWidgets('차단이 거절되면 방에 머물며 원인을 안내한다', (tester) async {
    const failure = ChatException(ChatFailure.notBlockable);
    final repository = _Room(blockTarget: _target)..blockFailure = failure;
    var left = 0;
    await _pump(tester, repository, onLeft: () => left++);

    await _openBlock(tester);
    await _answer(tester, confirm: true);

    expect(repository.blocks, ['1']);
    expect(left, 0);
    expect(find.text(chatFailureMessage(failure)), findsOneWidget);
  });

  testWidgets('사용할 수 없는 단어로 거절되면 글을 남기고 고칠 때까지 입력창을 오류로 표시한다', (tester) async {
    const failure = ChatException(ChatFailure.forbiddenWord);
    final repository = _Room()..sendFailure = failure;
    await _pump(tester, repository);
    MessageInputBar input() =>
        tester.widget<MessageInputBar>(find.byType(MessageInputBar));
    final field = find.descendant(
      of: find.byType(MessageInputBar),
      matching: find.byType(TextField),
    );

    await tester.enterText(field, '금지된 말');
    await tester.pump();
    await tester.tap(find.byTooltip('보내기'));
    await tester.pumpAndSettle();

    expect(repository.sent, ['금지된 말']);
    expect(input().controller.text, '금지된 말');
    expect(input().invalid, isTrue);
    expect(find.text(chatFailureMessage(failure)), findsOneWidget);

    await tester.enterText(field, '고친 말');
    await tester.pump();

    expect(input().invalid, isFalse);
    expect(find.byKey(const ValueKey('chat_forbidden_word')), findsNothing);
  });
}
