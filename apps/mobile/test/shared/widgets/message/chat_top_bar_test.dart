import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_icon.dart';
import 'package:highfive/shared/widgets/app_tag.dart';
import 'package:highfive/shared/widgets/message/chat_top_bar.dart';

Future<void> _pump(WidgetTester tester, PreferredSizeWidget bar) =>
    tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(appBar: bar),
      ),
    );

void main() {
  testWidgets('공연방 상단은 버튼 영역과 제목·부제를 시안의 간격으로 배치한다', (tester) async {
    final theme = AppTheme.concertDark;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          appBar: ChatTopBar(
            type: ChatTopBarType.jointPerformanceChat,
            title: '공연 이름',
            subtitles: const ['구분', '인원'],
            backTooltip: 'back',
            onBack: () {},
            membersTooltip: 'members',
            onMembers: () {},
            moreTooltip: 'more',
            onMore: () {},
          ),
        ),
      ),
    );
    final bar = tester.getRect(find.byType(ChatTopBar));
    final back = tester.getRect(find.byTooltip('back'));
    final title = tester.getRect(find.text('공연 이름'));
    final subtitle = tester.getRect(find.text('구분'));
    expect(bar.height, 64);
    expect(back.size, const Size.square(44));
    expect(back.left - bar.left, 6);
    expect(back.top - bar.top, 10);
    expect(title.left - back.right, 10);
    expect(subtitle.top - title.bottom, 3);
    final foreground = theme.extension<AppColors>()!.labelSupporting;
    expect(tester.widget<Text>(find.text('구분')).style?.color, foreground);
    final icons = tester.widgetList<AppIcon>(find.byType(AppIcon));
    expect(icons.map((icon) => icon.color), everyElement(foreground));
    expect(icons.last.icon, AppIcons.concertMore);
  });

  testWidgets('작은 화면에서 글씨를 두 배로 키워도 공연방 상단의 두 줄이 잘리지 않는다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const scaler = TextScaler.linear(2);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.concertDark,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: scaler),
          child: Scaffold(
            appBar: ChatTopBar(
              type: ChatTopBarType.jointPerformanceChat,
              textScaler: scaler,
              title: '공연 이름',
              subtitles: const ['대표자 채팅', '참여 13명'],
              backTooltip: 'back',
              onBack: () {},
              membersTooltip: 'members',
              onMembers: () {},
              moreTooltip: 'more',
              onMore: () {},
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final header = tester.getRect(find.byType(ChatTopBar));
    final title = tester.getRect(find.text('공연 이름'));
    final subtitle = tester.getRect(find.text('대표자 채팅'));
    expect(header.height, greaterThan(64));
    expect(title.top, greaterThanOrEqualTo(header.top));
    expect(subtitle.bottom, lessThanOrEqualTo(header.bottom));
  });

  testWidgets('채팅 상단 아이콘은 현재 표면의 전경색을 따른다', (tester) async {
    for (final theme in [AppTheme.light, AppTheme.concertDark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            appBar: ChatTopBar(
              type: ChatTopBarType.chat,
              title: '',
              subtitles: const [],
              backTooltip: 'back',
              onBack: () {},
              moreTooltip: 'more',
              onMore: null,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final icons = tester.widgetList<AppIcon>(find.byType(AppIcon));
      expect(icons, hasLength(2));
      expect(
        icons.map((icon) => icon.color),
        everyElement(theme.extension<AppColors>()!.iconNormal),
      );
    }
  });

  testWidgets('뒤로·더보기 버튼이 각자의 콜백을 부른다', (tester) async {
    var backs = 0;
    var mores = 0;
    await _pump(
      tester,
      ChatTopBar(
        type: ChatTopBarType.chat,
        title: '오프비트',
        subtitles: const ['1시간 내 답변'],
        backTooltip: '뒤로',
        onBack: () => backs++,
        moreTooltip: '더보기',
        onMore: () => mores++,
      ),
    );

    await tester.tap(find.byTooltip('뒤로'));
    expect((backs, mores), (1, 0));

    await tester.tap(find.byTooltip('더보기'));
    expect((backs, mores), (1, 1));
  });

  testWidgets('채팅창은 프로필과 문의 태그를, 합동공연채팅은 참여자 버튼을 보인다', (tester) async {
    var members = 0;
    for (final type in ChatTopBarType.values) {
      await _pump(
        tester,
        ChatTopBar(
          type: type,
          title: '오프비트',
          subtitles: const ['대표자 채팅', '참여 13명'],
          inquiryDirection: InquiryDirection.sent,
          backTooltip: '뒤로',
          onBack: () {},
          membersTooltip: '참여자',
          onMembers: () => members++,
          moreTooltip: '더보기',
          onMore: () {},
        ),
      );
      final isChat = type == ChatTopBarType.chat;
      expect(
        find.byType(CircleAvatar),
        isChat ? findsOneWidget : findsNothing,
        reason: '$type',
      );
      expect(
        find.byType(AppRoundTag),
        isChat ? findsOneWidget : findsNothing,
        reason: '$type',
      );
      expect(
        find.byTooltip('참여자'),
        isChat ? findsNothing : findsOneWidget,
        reason: '$type',
      );
    }

    await tester.tap(find.byTooltip('참여자'));
    expect(members, 1);
  });
}
