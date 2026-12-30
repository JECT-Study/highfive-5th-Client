import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/home/presentation/views/home_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/highfive_brand_mark.dart';

import '../../../../support/capture.dart';

void main() {
  setUpAll(loadCaptureFonts);

  testWidgets('바로가기 버튼이 공연 만들기·팀 모집 콜백을 부른다', (tester) async {
    usePhoneSize(tester);
    var createConcert = 0;
    var findRecruitments = 0;
    await tester.pumpWidget(
      capturable(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: HomeView(
            onCreateConcert: () => createConcert++,
            onFindRecruitments: () => findRecruitments++,
            onOpenNotifications: () {},
            onOpenSettings: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await capture(tester, 'home-empty');

    await tester.tap(find.byKey(HomeView.createConcertKey));
    expect(createConcert, 1);
    expect(findRecruitments, 0);
    await tester.tap(find.byKey(HomeView.findRecruitmentsKey));

    expect(createConcert, 1);
    expect(findRecruitments, 1);
  });

  testWidgets('안 읽은 알림이 있을 때만 종에 점을 찍고, 종은 알림 화면을 연다', (tester) async {
    var opened = 0;
    Widget home({required bool unread}) => MaterialApp(
      theme: AppTheme.light,
      home: HomeView(
        onCreateConcert: () {},
        onFindRecruitments: () {},
        onOpenNotifications: () => opened++,
        onOpenSettings: () {},
        hasUnreadNotifications: unread,
      ),
    );

    await tester.pumpWidget(home(unread: false));
    expect(find.byKey(HomeView.unreadDotKey), findsNothing);

    await tester.pumpWidget(home(unread: true));
    expect(find.byKey(HomeView.unreadDotKey), findsOneWidget);
    expect(find.byTooltip('알림, 안 읽은 알림 있음'), findsOneWidget);

    await tester.tap(find.byKey(HomeView.notificationsKey));
    expect(opened, 1);
  });

  testWidgets('좁은 폭(320)에서도 넘치지 않는다', (tester) async {
    usePhoneSize(tester, width: 320, height: 640);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HomeView(
          onCreateConcert: () {},
          onFindRecruitments: () {},
          onOpenNotifications: () {},
          onOpenSettings: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(HighfiveBrandMark), findsOneWidget);
    // 앱바는 심볼만 보이고, 화면 낭독기는 심볼을 브랜드 이름으로 읽는다.
    expect(find.byType(HighfiveWordmark), findsNothing);
    expect(find.bySemanticsLabel('하이파이브'), findsOneWidget);
    expect(find.byKey(HomeView.createConcertKey), findsOneWidget);
  });

  testWidgets('상단 종은 알림, 톱니는 설정 콜백을 부른다', (tester) async {
    usePhoneSize(tester);
    var notifications = 0;
    var settings = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HomeView(
          onCreateConcert: () {},
          onFindRecruitments: () {},
          onOpenNotifications: () => notifications++,
          onOpenSettings: () => settings++,
        ),
      ),
    );

    await tester.tap(find.byKey(HomeView.notificationsKey));
    expect((notifications, settings), (1, 0));
    await tester.tap(find.byKey(HomeView.settingsKey));
    expect((notifications, settings), (1, 1));
  });
}
