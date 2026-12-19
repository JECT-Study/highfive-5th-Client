import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/dto/chat_dto.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/chat_dto_mapper.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/chat_room_view.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_status.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/message/message_input_bar.dart';

class _Room extends Fake implements ChatRepository {
  _Room({this.blockTarget});

  final ChatBlockTarget? blockTarget;
  final blocks = <String>[];
  final sent = <String>[];
  final updates = StreamController<ChatRoom>.broadcast();
  ChatException? blockFailure;
  ChatException? sendFailure;

  @override
  int get roleRevision => 0;

  @override
  Stream<ChatRoom> watchRoom(String roomId) => updates.stream;

  ChatRoom snapshot(String roomId, ChatBlockTarget? target) => ChatRoom(
    id: roomId,
    target: ChatDemoFixture.target,
    kind: ChatRoomKind.inquiry,
    messages: const [],
    access: const ChatRoomAccess(canSend: true, canDecide: false),
    viewer: const ChatViewer(teamIds: {'2'}),
    blockTarget: target,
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

const _target = ChatBlockTarget(
  bandName: '오프비트',
  nickname: '김민수',
  userId: 9,
  bandId: 3,
);

Future<void> _pump(
  WidgetTester tester,
  _Room repository, {
  VoidCallback? onLeft,
}) async {
  final container = ProviderContainer(
    overrides: [chatRepositoryProvider.overrideWithValue(repository)],
  );
  addTearDown(() {
    container.dispose();
    unawaited(repository.updates.close());
  });
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.concertDark,
        home: ChatRoomView(roomId: '1', onBack: () {}, onLeft: onLeft),
      ),
    ),
  );
  repository.updates.add(repository.snapshot('1', repository.blockTarget));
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
  for (final (userId, bandId) in [(null, 3), (9, null), (0, 3), (9, -1)]) {
    testWidgets('초기 식별자 $userId/$bandId 가 불명확하면 차단 메뉴를 숨긴다', (tester) async {
      final repository = _Room(
        blockTarget: chatBlockTargetOf(
          ChatBlockTargetDto.fromJson({
            'userId': userId,
            'bandId': bandId,
            'bandName': _target.bandName,
            'nickname': _target.nickname,
          }),
        ),
      );
      var left = 0;
      await _pump(tester, repository, onLeft: () => left++);
      await tester.tap(find.byTooltip('더보기'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('chat_room_menu_block')), findsNothing);
      expect(find.byType(AppDialog), findsNothing);
      expect(repository.blocks, isEmpty);
      expect(left, 0);
    });
  }

  for (final (scenario, target) in [
    ('없어짐', null),
    (
      '표시 이름 변경',
      const ChatBlockTarget(
        bandName: '다른 밴드',
        nickname: '다른 대표자',
        userId: 9,
        bandId: 3,
      ),
    ),
    (
      '같은 이름의 새 대표자',
      ChatBlockTarget(
        bandName: _target.bandName,
        nickname: _target.nickname,
        userId: 10,
        bandId: 3,
      ),
    ),
    (
      '밴드 ID 변경',
      ChatBlockTarget(
        bandName: _target.bandName,
        nickname: _target.nickname,
        userId: 9,
        bandId: 4,
      ),
    ),
    (
      'ID 누락',
      ChatBlockTarget(bandName: _target.bandName, nickname: _target.nickname),
    ),
    (
      '유효하지 않은 ID',
      ChatBlockTarget(
        bandName: _target.bandName,
        nickname: _target.nickname,
        userId: 0,
        bandId: 3,
      ),
    ),
  ]) {
    testWidgets('확인 중 대상 $scenario: 차단하거나 나가지 않고 다시 확인하도록 안내한다', (
      tester,
    ) async {
      final repository = _Room(blockTarget: _target);
      var left = 0;
      await _pump(tester, repository, onLeft: () => left++);
      await _openBlock(tester);

      repository.updates.add(repository.snapshot('1', target));
      await tester.pumpAndSettle();
      await _answer(tester, confirm: true);

      expect(repository.blocks, isEmpty);
      expect(left, 0);
      expect(find.byType(AppNotice), findsOneWidget);
    });
  }

  testWidgets('처음부터 식별자가 없는 모델도 차단 메뉴를 숨긴다', (tester) async {
    final repository = _Room(
      blockTarget: ChatBlockTarget(
        bandName: _target.bandName,
        nickname: _target.nickname,
      ),
    );
    var left = 0;
    await _pump(tester, repository, onLeft: () => left++);
    await tester.tap(find.byTooltip('더보기'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chat_room_menu_block')), findsNothing);
    expect(find.byType(AppDialog), findsNothing);
    expect(repository.blocks, isEmpty);
    expect(left, 0);
  });

  testWidgets('같은 대상의 새 스냅샷은 확인대로 차단한다', (tester) async {
    final repository = _Room(blockTarget: _target);
    var left = 0;
    await _pump(tester, repository, onLeft: () => left++);
    await _openBlock(tester);
    final rebuilt = ChatBlockTarget(
      bandName: _target.bandName,
      nickname: _target.nickname,
      userId: _target.userId,
      bandId: _target.bandId,
    );
    expect(identical(_target, rebuilt), isFalse);
    repository.updates.add(repository.snapshot('1', rebuilt));
    await tester.pumpAndSettle();
    await _answer(tester, confirm: true);
    expect(repository.blocks, ['1']);
    expect(left, 1);
  });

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
