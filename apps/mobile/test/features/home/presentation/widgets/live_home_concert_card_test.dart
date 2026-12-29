import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/live_home_carousel.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/models/my_concert.dart';
import 'package:highfive/features/home/presentation/widgets/live_home_concert_card.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_icon.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/app_tag.dart';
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
            selling: true,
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
    final tags = tester.widgetList<AppTag>(find.byType(AppTag));
    expect(
      tags.first.backgroundColor,
      AppColors.concertDark.primaryTintSurface,
    );
    expect(tags.first.foregroundColor, AppColors.concertDark.accentText);
    expect(tags.last.backgroundColor, isNull);
    expect(find.byType(AppButton), findsNothing);
    await tester.tap(find.text(schedule.value));
    expect(opened, 1);
  });

  testWidgets('판매가 닫힌 요약 카드는 판매 중 강조색과 당일 QR을 쓰지 않는다', (tester) async {
    await _show(
      tester,
      LiveHomeConcertCard(
        title: '공연',
        statusLabel: '판매 마감',
        type: HomeShowCardType.summary,
        isHost: true,
        onOpenDetail: () {},
        onOpenApplicationQr: () => fail('당일 외에 QR이 열렸어요.'),
      ),
    );
    final status = tester.widget<AppTag>(find.byType(AppTag).first);
    expect(status.backgroundColor, AppColors.light.entryAvailableSurface);
    expect(find.byType(AppButton), findsNothing);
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

  // 실제 Pretendard와 실제 홈 목록에서 카드의 동작이 글자 크기·폭마다 잘리지 않는지 본다.
  group('실제 Pretendard 홈 목록', () {
    setUpAll(() async {
      final loader = FontLoader('Pretendard');
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        loader.addFont(
          rootBundle.load('assets/fonts/pretendard/Pretendard-$weight.otf'),
        );
      }
      await loader.load();
    });

    const concert = MyConcert(
      concertId: 1,
      title: '현장 공연',
      status: ConcertStatus.saleClosed,
      performDate: '2026-12-20',
      startTime: '19:00',
      area: '홍대',
      isHost: true,
      posterImageUrl: null,
    );

    // 카드를 실제 목록에 넣고, 카드가 목록 높이를 꽉 채우며 줄 안 동작이 카드 안에서 눌리는지 본다.
    Future<Rect> pump(
      WidgetTester tester,
      Widget card, {
      required double width,
      required double scale,
      required Finder button,
    }) async {
      tester.view
        ..physicalSize = Size(width, 1600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _show(
        tester,
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Align(
            alignment: Alignment.topCenter,
            child: LiveHomeCarousel(
              concerts: const [concert],
              today: DateTime(2026, 12, 20),
              index: 0,
              onSelected: (_) {},
              current: card,
            ),
          ),
        ),
      );
      final cardRect = tester.getRect(find.byType(HomeShowCard));
      final buttonRect = tester.getRect(button);
      expect(tester.takeException(), isNull);
      expect(button, findsOneWidget);
      expect(button.hitTestable(), findsOneWidget);
      expect(cardRect.contains(buttonRect.topLeft), isTrue);
      expect(cardRect.contains(buttonRect.bottomRight), isTrue);
      expect(
        cardRect.height,
        closeTo(
          LiveHomeCarousel.cardHeight(
            tester.element(find.byType(LiveHomeCarousel)),
          ),
          0.1,
        ),
      );
      return cardRect;
    }

    for (final (width, scale) in const [
      (320.0, 0.85),
      (320.0, 1.0),
      (390.0, 1.0),
      (320.0, 2.0),
      (320.0, 3.12),
    ]) {
      testWidgets('당일 카드의 입장 버튼은 폭 $width, 글자 $scale배에서 잘리지 않고 눌린다', (
        tester,
      ) async {
        const stats = [
          (label: '예정', value: '10명'),
          (label: '대기', value: '2명'),
          (label: '입장', value: '3명'),
        ];
        const notice = '판매 종료 안내';
        var detail = 0;
        var qr = 0;
        var entry = 0;
        final button = find.widgetWithText(AppButton, '현장 입장 시작');
        final cardRect = await pump(
          tester,
          LiveHomeConcertCard(
            title: concert.title,
            statusLabel: '공연 당일',
            type: HomeShowCardType.dDay,
            isHost: concert.isHost,
            stats: stats,
            startTime: concert.startTime,
            applicationNotice: notice,
            onOpenDetail: () => detail++,
            onOpenApplicationQr: () => qr++,
            onOpenEntry: () => entry++,
          ),
          width: width,
          scale: scale,
          button: button,
        );
        for (final text in [notice, ...stats.map((stat) => stat.value)]) {
          expect(find.text(text), findsOneWidget);
          expect(
            cardRect.contains(tester.getRect(find.text(text)).center),
            isTrue,
          );
        }
        await tester.tap(button);
        expect((detail, qr, entry), (0, 0, 1));
      });
    }

    testWidgets('개설 전 카드는 밴드가 많아도 큰 글자에서 모집 자리와 개설 버튼이 눌린다', (tester) async {
      var created = 0;
      var detail = 0;
      final bands = [for (var i = 1; i <= 9; i++) (name: '밴드$i', image: null)];
      final button = find.widgetWithText(AppButton, '티켓 신청 페이지 만들기');
      final cardRect = await pump(
        tester,
        LiveHomeConcertCard(
          title: concert.title,
          statusLabel: '티켓 판매 전',
          type: HomeShowCardType.ticket,
          isHost: true,
          bands: bands,
          recruiting: true,
          onOpenDetail: () => detail++,
          onOpenTickets: () => created++,
        ),
        width: 320,
        scale: 3.12,
        button: button,
      );
      for (final text in [bands.first.name, '모집 중']) {
        expect(find.text(text), findsOneWidget);
        expect(
          cardRect.contains(tester.getRect(find.text(text)).center),
          isTrue,
        );
      }
      await tester.tap(button);
      expect((created, detail), (1, 0));
    });

    // 판매 단계 공연(하루 전 판매 중)만 있는 목록과 추가 카드.
    final selling = concert.copyWith(
      status: ConcertStatus.selling,
      performDate: '2026-12-21',
    );

    Future<({Rect card, Rect add})> pumpSelling(
      WidgetTester tester,
      Widget card, {
      required double width,
      required double scale,
    }) async {
      tester.view
        ..physicalSize = Size(width, 1600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _show(
        tester,
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Align(
            alignment: Alignment.topCenter,
            child: LiveHomeCarousel(
              concerts: [selling],
              today: DateTime(2026, 12, 20),
              index: 0,
              onSelected: (_) {},
              onCreate: () {},
              current: card,
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      return (
        card: tester.getRect(find.byType(HomeShowCard)),
        add: tester.getRect(find.byType(HomeShowAddCard)),
      );
    }

    for (final (width, scale) in const [(382.0, 1.0), (320.0, 3.12)]) {
      testWidgets(
        '판매 단계 목록의 요약 카드는 폭 $width, 글자 $scale배에서 추가 카드와 같은 면을 쓰고 집계 칸은 글자만큼만 그린다',
        (tester) async {
          const stats = [
            (label: '신청', value: '31건'),
            (label: '입금 대기', value: '4건'),
          ];
          const schedule = (label: '다음 일정', value: '12.21 리허설');
          final (:card, :add) = await pumpSelling(
            tester,
            LiveHomeConcertCard(
              title: selling.title,
              statusLabel: '티켓 판매 중',
              type: HomeShowCardType.summary,
              isHost: false,
              details: const ['12.21(월)', '홍대', '3팀'],
              stats: stats,
              nextSchedule: schedule,
              onOpenDetail: () {},
            ),
            width: width,
            scale: scale,
          );
          expect(card.top, closeTo(add.top, .1));
          expect(card.height, closeTo(add.height, .1));
          for (final stat in [...stats, schedule]) {
            final tile = tester.getRect(
              find
                  .ancestor(
                    of: find.text(stat.label),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            );
            final value = tester.getRect(find.text(stat.value));
            expect(
              tile.bottom - value.bottom,
              lessThanOrEqualTo(AppSpacing.x3),
            );
            expect(card.intersect(tile), tile);
          }
        },
      );
    }

    testWidgets('판매 중 목록에 개설 전 응답이 오면 가장 큰 글자의 좁은 폭에서도 개설 버튼이 카드 안에서 눌린다', (
      tester,
    ) async {
      var created = 0;
      final (:card, add: _) = await pumpSelling(
        tester,
        LiveHomeConcertCard(
          title: selling.title,
          statusLabel: '티켓 판매 전',
          type: HomeShowCardType.ticket,
          isHost: true,
          bands: [for (var i = 1; i <= 9; i++) (name: '밴드$i', image: null)],
          recruiting: true,
          onOpenDetail: () {},
          onOpenTickets: () => created++,
        ),
        width: 320,
        scale: 3.12,
      );
      final button = find.byType(AppButton);
      expect(button.hitTestable(), findsOneWidget);
      final rect = tester.getRect(button);
      expect(card.intersect(rect), rect);
      await tester.tap(button);
      expect(created, 1);
    });
  });
}
