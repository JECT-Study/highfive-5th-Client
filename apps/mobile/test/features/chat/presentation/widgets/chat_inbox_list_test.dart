import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/models/chat_inbox_item.dart';
import 'package:highfive/features/chat/presentation/widgets/chat_inbox_list.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/message/inquiry_list_item.dart';
import 'package:highfive/shared/widgets/message/profile_badge.dart';

void main() {
  final item = ChatInboxItem(
    roomId: 'room-a',
    name: '오프비트',
    subtitle: 'Loud Sunday 합동공연 공고',
    message: '소음공장 팀에서 단체 채팅에 초대했어요.',
    updatedAt: DateTime(2026, 11, 28, 15, 31),
    tab: ChatInboxTab.sent,
    unreadCount: 1,
  );

  testWidgets('방을 누르면 해당 식별자로만 열고 미확인 개수를 표시한다', (tester) async {
    String? opened;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ChatInboxList(items: [item], onOpenRoom: (id) => opened = id),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('chat_inbox_room_room-a')));

    expect(opened, 'room-a');
    expect(tester.widget<ProfileBadge>(find.byType(ProfileBadge)).count, 1);
  });

  testWidgets('서버에서 알림을 끈 방은 이름 옆 표시와 회색 안 읽은 수로 그린다', (tester) async {
    final muted = ChatInboxItem(
      roomId: 'room-a',
      name: item.name,
      subtitle: item.subtitle,
      message: item.message,
      updatedAt: item.updatedAt,
      tab: item.tab,
      unreadCount: 2,
      muted: true,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ChatInboxList(items: [muted], onOpenRoom: (_) {}),
        ),
      ),
    );

    expect(
      tester.widget<InquiryListItem>(find.byType(InquiryListItem)).muted,
      isTrue,
    );
    expect(
      tester.widget<ProfileBadge>(find.byType(ProfileBadge)).muted,
      isTrue,
    );
  });

  for (final (unread, expected) in <(int?, int)>[(null, 0), (0, 0), (3, 3)]) {
    testWidgets('안 읽은 수 $unread는 배지 개수 $expected로 그린다', (tester) async {
      final room = ChatInboxItem(
        roomId: 'room-a',
        name: item.name,
        subtitle: item.subtitle,
        message: item.message,
        updatedAt: item.updatedAt,
        tab: item.tab,
        unreadCount: unread,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ChatInboxList(items: [room], onOpenRoom: (_) {}),
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey('chat_inbox_room_room-a')),
        findsOneWidget,
      );
      expect(
        tester.widget<ProfileBadge>(find.byType(ProfileBadge)).count,
        expected,
      );
    });
  }

  testWidgets('빈 목록에는 방 진입 컨트롤이 없다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ChatInboxList(items: const [], onOpenRoom: (_) {}),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('chat_inbox_empty')), findsOneWidget);
    expect(find.byType(InquiryListItem), findsNothing);
  });

  testWidgets('좁은 폭과 큰 글씨에도 행이 넘치지 않는다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 812);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: ChatInboxList(items: [item], onOpenRoom: (_) {}),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('수신함 목록의 실제 위젯을 headless로 캡처한다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 812);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final loader = FontLoader('Pretendard')
        ..addFont(
          rootBundle.load('assets/fonts/pretendard/Pretendard-Regular.otf'),
        )
        ..addFont(
          rootBundle.load('assets/fonts/pretendard/Pretendard-SemiBold.otf'),
        );
      await loader.load();
    });
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: RepaintBoundary(
          key: key,
          child: Scaffold(
            body: ChatInboxList(items: [item], onOpenRoom: (_) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(InquiryListItem), findsOneWidget);
    final path = Platform.environment['CHAT_EVIDENCE_DIR'];
    if (path != null) {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$path/inbox-list.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
}
