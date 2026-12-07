import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/home/presentation/widgets/live_home_concert_card.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/home/home_show_card.dart';

Future<void> _show(WidgetTester tester, Widget card) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: ListView(children: [card])),
  ),
);

void main() {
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
    var tickets = 0;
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
        onOpenTickets: () => tickets++,
        onOpenEntry: () => entry++,
      ),
    );
    final card = tester.widget<HomeShowCard>(find.byType(HomeShowCard));
    expect(card.stats, stats);
    expect(find.byType(AppNotice), findsNothing);
    await tester.tap(find.widgetWithText(AppButton, card.primaryLabel!));
    await tester.tap(find.widgetWithText(AppButton, card.secondaryLabel!));
    expect((detail, tickets, entry), (0, 1, 1));
  });
}
