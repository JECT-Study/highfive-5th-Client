import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/home/presentation/widgets/live_home_concert_card.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_icon.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/home/home_show_card.dart';

Future<void> _show(WidgetTester tester, Widget card) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: ListView(children: [card])),
  ),
);

void main() {
  testWidgets('판매 중일 때 신청 수·입금 대기·일정을 한 줄에 표시하고 카드로 공연을 연다', (tester) async {
    var opened = 0;
    const stats = [(label: '신청', value: '31건'), (label: '입금 대기', value: '4건')];
    const schedule = (label: '이번 달 다음 일정', value: '10.18 합주실 리허설');
    await _show(
      tester,
      Center(
        child: SizedBox(
          width: 335,
          child: LiveHomeConcertCard(
            title: '가을 공연',
            statusLabel: '티켓 판매 중',
            type: HomeShowCardType.summary,
            isHost: true,
            stats: stats,
            nextSchedule: schedule,
            onOpenDetail: () => opened++,
            onOpenTickets: () => fail('판매 중인 카드에서 티켓 개설로 이동했어요.'),
          ),
        ),
      ),
    );
    final counts = [
      for (final stat in [...stats, schedule])
        tester.getRect(find.text(stat.value)),
    ];
    expect(counts.map((rect) => rect.top).toSet(), hasLength(1));
    expect(counts[2].left, greaterThan(counts[1].right));
    expect(find.byTooltip(schedule.value), findsOneWidget);
    expect(find.byType(AppButton), findsNothing);
    await tester.tap(find.text(schedule.value));
    expect(opened, 1);
  });

  testWidgets('운영 조회에 실패해도 공연 상세와 재시도는 독립적으로 열린다', (tester) async {
    var opened = 0;
    var retried = 0;
    await _show(
      tester,
      LiveHomeConcertCard(
        title: '동아리 공연',
        statusLabel: '공연 당일',
        type: HomeShowCardType.dDay,
        isHost: false,
        notice: '입장 현황을 불러오지 못했어요.',
        onRetry: () => retried++,
        onOpenDetail: () => opened++,
      ),
    );

    final card = tester.widget<HomeShowCard>(find.byType(HomeShowCard));
    expect(card.stats, isEmpty);
    expect(card.primaryLabel, isNull);
    expect(card.secondaryLabel, isNull);
    expect(find.byType(AppButton), findsNothing);
    await tester.tap(find.text(card.title));
    await tester.tap(find.byKey(LiveHomeConcertCard.retryKey));
    expect((opened, retried), (1, 1));
  });

  testWidgets('판매 한도 초과는 재시도 대상이 아니고 다음 현황에서 해제된다', (tester) async {
    Widget card(int? limit) => LiveHomeConcertCard(
      title: '현장 공연',
      statusLabel: '공연 당일',
      type: HomeShowCardType.dDay,
      isHost: false,
      exceededSalesLimit: limit,
      onOpenDetail: () {},
    );

    await _show(tester, card(23));
    final warning = tester.widget<AppNotice>(find.byType(AppNotice));
    expect(warning.type, AppNoticeType.warning);
    expect(warning.message, contains('23'));
    expect(warning.onAction, isNull);
    expect(warning.actionLabel, isNull);

    await _show(tester, card(null));
    expect(find.byType(AppNotice), findsNothing);
  });

  testWidgets('당일 현황과 열린 화면만 연결하고 하위 버튼은 카드 이동을 일으키지 않는다', (tester) async {
    var detail = 0;
    var qr = 0;
    var entry = 0;
    const stats = [
      (label: '입장 인원', value: '3명'),
      (label: '입금 확인 인원', value: '7명'),
    ];
    await _show(
      tester,
      LiveHomeConcertCard(
        title: '현장 공연',
        statusLabel: '공연 당일',
        type: HomeShowCardType.dDay,
        isHost: true,
        stats: stats,
        onOpenDetail: () => detail++,
        startTime: '19:00',
        onOpenApplicationQr: () => qr++,
        onOpenEntry: () => entry++,
      ),
    );
    final card = tester.widget<HomeShowCard>(find.byType(HomeShowCard));
    expect(card.stats, stats);
    expect(find.byType(AppNotice), findsNothing);
    await tester.tap(find.widgetWithText(AppButton, card.primaryLabel!));
    await tester.tap(find.widgetWithText(AppButton, card.secondaryLabel!));
    expect((detail, qr, entry), (0, 1, 1));
    expect(card.title, contains('19:00'));
    expect(card.details, ['현장 공연']);
    expect(card.roleLabel, isNull);
    final buttons = tester.widgetList<AppButton>(find.byType(AppButton));
    expect(
      buttons.map((button) => button.variant),
      everyElement(AppButtonVariant.fill),
    );
    expect(
      tester.widgetList<AppIcon>(find.byType(AppIcon)).map((i) => i.icon),
      [AppIcons.qr, AppIcons.enter],
    );
    await tester.tap(find.text(card.details.single));
    expect(detail, 1);
  });

  testWidgets('신청을 마감한 공연은 신청 QR을 숨겨도 현장 입장을 유지한다', (tester) async {
    var entries = 0;
    const message = '판매 종료 안내';
    await _show(
      tester,
      LiveHomeConcertCard(
        title: '현장 공연',
        type: HomeShowCardType.dDay,
        isHost: false,
        statusLabel: '마감',
        applicationNotice: message,
        onOpenDetail: () {},
        onOpenEntry: () => entries++,
        onOpenApplicationQr: () => fail('마감 후에 신청 QR이 열렸어요.'),
      ),
    );
    final card = tester.widget<HomeShowCard>(find.byType(HomeShowCard));
    expect(card.onSecondaryPressed, isNull);
    expect(find.text(message), findsOneWidget);
    expect(find.byType(AppButton), findsOneWidget);
    await tester.tap(find.byType(AppButton));
    expect(entries, 1);
  });

  testWidgets('티켓이 없는 공연은 주최 측만 개설하고 다른 밴드는 공연으로 진입한다', (tester) async {
    var created = 0;
    var opened = 0;
    Widget show(bool host) => LiveHomeConcertCard(
      title: '봄 공연',
      statusLabel: '티켓 판매 전',
      type: HomeShowCardType.ticket,
      isHost: host,
      onOpenDetail: () => opened++,
      onOpenTickets: () => created++,
      recruiting: true,
      bands: const [(name: '밴드', image: null)],
    );
    await _show(tester, show(true));
    expect(
      tester.widget<HomeShowCard>(find.byType(HomeShowCard)).openSlotLabel,
      isNotNull,
    );
    await tester.tap(find.byType(AppButton));
    expect((created, opened), (1, 0));
    await _show(tester, show(false));
    expect(find.byType(AppButton), findsNothing);
    await tester.tap(find.byType(HomeShowCard));
    expect((created, opened), (1, 1));
  });

  testWidgets('좁은 화면에서도 신청 QR과 입장 중 가능한 동작만 표시한다', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 780)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var qr = 0;
    await _show(
      tester,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: LiveHomeConcertCard(
            title: '아주 긴 공연 제목' * 12,
            statusLabel: '공연 당일',
            type: HomeShowCardType.dDay,
            isHost: true,
            onOpenDetail: () {},
            onOpenApplicationQr: () => qr++,
            stats: const [
              (label: '예정', value: '10명'),
              (label: '대기', value: '2명'),
              (label: '입장', value: '3명'),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(AppButton), findsOneWidget);
    await tester.tap(find.byType(AppButton));
    expect(qr, 1);
  });
}
