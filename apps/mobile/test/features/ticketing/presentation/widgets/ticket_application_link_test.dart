import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/live_home_ticket_qr.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_page_repository.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_page_providers.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_application_link.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_price_format.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_bottom_sheet.dart';

import '../../../../support/capture.dart';

const _host = 'ticket.example.test';

/// 한국 시간 2030-02-17 19:00.
final _closes = DateTime.utc(2030, 2, 17, 10);

const _account = LiveTicketAccount(
  bankName: '테스트은행',
  accountNumber: '000-0000-0000',
  accountHolder: '테스트 예금주',
);

LiveTicketPage _page({
  int? price = 15000,
  LiveTicketAccount? account = _account,
}) => LiveTicketPage(
  ticketPageId: 3,
  slug: 'qr-page',
  status: TicketSalesStatus.open,
  price: price,
  salesLimit: 30,
  appliedCount: 18,
  paidCount: 10,
  remainingCount: 12,
  canManage: true,
  autoClosesAt: _closes,
  cancelDeadline: _closes,
  concertTitle: '테스트 합동공연',
  // 입금 확인 담당자는 예금주가 아니다.
  accountOwner: const LiveTicketOwner(
    userId: 1,
    nickname: '입금 확인 담당자',
    bandNames: [],
  ),
  account: account,
);

class _Tickets extends Fake implements LiveTicketPageRepository {
  _Tickets(this.page);

  final LiveTicketPage page;

  @override
  Future<LiveTicketPage?> fetch(int concertId) async => page;
}

final _sheet = find.byType(AppBottomSheet);
final _details = find.byKey(const ValueKey('ticketLink_details'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 시안과 같은 글자 폭·줄 높이로 재기 위해 실제 글꼴을 읽는다. 테스트 기본 글꼴은 글자마다 네모다.
  setUpAll(() async {
    final pretendard = FontLoader('Pretendard');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      pretendard.addFont(
        rootBundle.load('assets/fonts/pretendard/Pretendard-$weight.otf'),
      );
    }
    await pretendard.load();
  });

  /// 공연 당일 홈 카드와 같은 경로로 시트를 연다.
  Future<void> openFromHome(
    WidgetTester tester,
    LiveTicketPage page, {
    required Size size,
  }) async {
    usePhoneSize(tester, width: size.width, height: size.height);
    final session = Object();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          liveTicketSessionProvider.overrideWith((_) => session),
          liveTicketPageRepositoryProvider.overrideWithValue(_Tickets(page)),
        ],
        child: MaterialApp(
          theme: AppTheme.appDefault,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const ValueKey('open'),
                onPressed: () => showLiveHomeTicketQr(
                  context,
                  concertId: 15,
                  title: page.concertTitle!,
                  applicationUriFor: (slug) =>
                      AppRoutes.ticketApplicationUri(_host, slug),
                ),
                child: const Text('QR'),
              ),
            ),
          ),
        ),
      ),
    );
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
  }

  Future<void> showPanel(
    WidgetTester tester,
    LiveTicketPage page, {
    required DateTime now,
    bool created = false,
  }) async {
    usePhoneSize(tester, width: 375, height: 812);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.appDefault,
          home: Scaffold(
            body: SingleChildScrollView(
              child: TicketApplicationLinkPanel(
                uri: AppRoutes.ticketApplicationUri(_host, page.slug)!,
                page: page,
                concertTitle: page.concertTitle,
                clock: () => now,
                created: created,
                onClose: created ? () {} : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 상세 칸의 값 글자(각 행의 오른쪽)를 위에서부터 읽는다.
  List<String> detailValues(WidgetTester tester) {
    final texts = tester
        .widgetList<Text>(
          find.descendant(of: _details, matching: find.byType(Text)),
        )
        .map((text) => text.data!)
        .toList();
    return [for (var i = 1; i < texts.length; i += 2) texts[i]];
  }

  testWidgets('375×812 홈 시트는 시안 좌표대로 스크롤 없이 QR·상세·주소·두 버튼을 보인다', (
    tester,
  ) async {
    await openFromHome(tester, _page(), size: const Size(375, 812));
    final sheet = tester.getRect(_sheet);
    expect(sheet.bottom, 812);
    expect(sheet.height, closeTo(700, 1));
    // Figma 2217:124657 BottomSheet 안의 좌표. 기준은 시트의 왼쪽 위다.
    Rect at(Finder finder) => tester.getRect(finder).shift(-sheet.topLeft);
    Rect key(String name) => at(find.byKey(ValueKey(name)));
    void near(Rect actual, Rect figma) {
      expect(actual.left, closeTo(figma.left, 1.5));
      expect(actual.top, closeTo(figma.top, 1.5));
      expect(actual.right, closeTo(figma.right, 1.5));
      expect(actual.bottom, closeTo(figma.bottom, 1.5));
    }

    expect(key('ticketLink_panel').top, closeTo(32, 1));
    near(key('ticketLink_qr'), const Rect.fromLTWH(67.5, 153, 240, 240));
    near(key('ticketLink_details'), const Rect.fromLTWH(20, 409, 335, 126));
    near(key('ticketLink_address'), const Rect.fromLTWH(20, 551, 335, 47));
    near(key('ticketLink_saveImage'), const Rect.fromLTWH(20, 614, 163.5, 52));
    near(
      key('ticketLink_shareImage'),
      const Rect.fromLTWH(191.5, 614, 163.5, 52),
    );
    final copy = key('ticketLink_copy');
    expect(copy.right, closeTo(347, 1.5));
    expect(copy.center.dy, closeTo(574.5, 1.5));
    // 글자 줄 상자는 앱 글자 토큰의 줄 높이를 따라 시안과 높이가 달라 글자 중심만 비교한다.
    expect(at(find.text('티켓 신청 페이지 QR')).center.dy, closeTo(45.5, 2));
    expect(at(find.text('테스트 합동공연')).center.dy, closeTo(97.5, 2));
    expect(at(find.text('남은 자리 12')).center.dy, closeTo(128.5, 2));
    final rows = find.descendant(of: _details, matching: find.byType(Text));
    for (final (index, figma) in [22.5, 49.5, 76.5, 103.5].indexed) {
      final row =
          at(rows.at(index * 2)).center.dy - key('ticketLink_details').top;
      expect(row, closeTo(figma, 2), reason: '상세 ${index + 1}행');
    }

    final scroll = tester.state<ScrollableState>(
      find.descendant(of: _sheet, matching: find.byType(Scrollable)),
    );
    expect(scroll.position.maxScrollExtent, 0);
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(320, 568), Size(382, 678)]) {
    testWidgets('${size.width.toInt()}폭에서도 버튼 글자가 잘리지 않고 주소는 한 줄이다', (
      tester,
    ) async {
      await openFromHome(tester, _page(), size: size);
      expect(tester.takeException(), isNull);
      final qr = find.byKey(const ValueKey('ticketLink_qr'));
      expect(tester.getSize(qr), const Size(240, 240));
      for (final name in [
        'ticketLink_copy',
        'ticketLink_saveImage',
        'ticketLink_shareImage',
      ]) {
        final button = find.byKey(ValueKey(name));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        expect(
          tester.getRect(button).bottom,
          lessThanOrEqualTo(tester.getRect(_sheet).bottom),
        );
        final label = tester.renderObject<RenderParagraph>(
          find.descendant(of: button, matching: find.byType(RichText)),
        );
        expect(label.didExceedMaxLines, isFalse, reason: name);
      }
      final address = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('ticketLink_open')),
          matching: find.byType(Text),
        ),
      );
      expect(address.maxLines, 1);
      expect(address.overflow, TextOverflow.ellipsis);
    });
  }

  testWidgets('현장 QR의 복사만 강조하고 개설 직후에는 보조 버튼을 유지한다', (tester) async {
    final copy = find.byKey(const ValueKey('ticketLink_copy'));
    Color? background() => tester
        .widget<Material>(
          find.descendant(of: copy, matching: find.byType(Material)),
        )
        .color;
    await showPanel(tester, _page(), now: _closes);
    expect(background(), AppColors.concertDark.accentStrong);
    final label = find.descendant(of: copy, matching: find.byType(Text));
    expect(
      tester.widget<Text>(label).style?.color,
      AppColors.concertDark.primaryTintSurface,
    );
    await showPanel(tester, _page(), now: _closes, created: true);
    expect(background(), AppColors.concertDark.raisedSurface);
  });

  testWidgets('유료 상세는 서버 계좌의 은행·번호와 예금주를 보이고 입금 확인 담당자는 보이지 않는다', (
    tester,
  ) async {
    await showPanel(tester, _page(), now: _closes);
    expect(detailValues(tester), [
      '1장당 ${formatTicketPrice(15000)}',
      '${_account.bankName} ${_account.accountNumber}',
      _account.accountHolder,
      '오늘 19:00',
    ]);
    expect(find.text('입금 확인 담당자'), findsNothing);
  });

  for (final (reason, page) in [
    ('무료', _page(price: null, account: null)),
    ('계좌를 받지 못한 유료', _page(account: null)),
  ]) {
    testWidgets('$reason 상세는 계좌 행을 만들지 않는다', (tester) async {
      await showPanel(tester, page, now: _closes);
      final price = page.price;
      expect(detailValues(tester), [
        price == null
            ? formatTicketPrice(null)
            : '1장당 ${formatTicketPrice(price)}',
        '오늘 19:00',
      ]);
    });
  }

  for (final (now, expected) in [
    (DateTime.utc(2030, 2, 16, 14, 59, 59), '02.17 19:00'),
    (DateTime.utc(2030, 2, 16, 15), '오늘 19:00'),
    (DateTime.utc(2030, 2, 17, 14, 59), '오늘 19:00'),
    (DateTime.utc(2031, 2, 17, 1), '02.17 19:00'),
  ]) {
    testWidgets('한국 시간 $now 기준 일시는 $expected로 보인다', (tester) async {
      await showPanel(tester, _page(), now: now);
      // 상단 일시와 상세의 신청 마감이 같은 값을 쓴다.
      expect(find.text(expected), findsNWidgets(2));
      expect(detailValues(tester).last, expected);
    });
  }
}
