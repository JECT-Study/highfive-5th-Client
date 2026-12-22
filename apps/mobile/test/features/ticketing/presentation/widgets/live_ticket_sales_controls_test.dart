import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_page_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/models/ticket_preview_concert.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_page_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_sales_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/live_ticket_page_view_model.dart';
import 'package:highfive/features/ticketing/presentation/views/concert_ticket_tab.dart';
import 'package:highfive/features/ticketing/presentation/widgets/concert_ticket_create_form.dart';
import 'package:highfive/features/ticketing/presentation/widgets/live_ticket_sales_controls.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';

class _PageRepository extends Fake implements LiveTicketPageRepository {
  LiveTicketPage page = _page();

  @override
  Future<LiveTicketPage?> fetch(int concertId) async => page;
}

class _SalesRepository extends Fake implements LiveTicketSalesRepository {
  final writes = <TicketSalesAction>[];
  final drafts = <LiveTicketPageDraft>[];
  Completer<void>? gate;

  @override
  Future<void> changeSales(int concertId, TicketSalesAction action) async {
    writes.add(action);
    await gate?.future;
  }

  @override
  Future<void> recreate(int concertId, LiveTicketPageDraft draft) async {
    drafts.add(draft);
  }
}

LiveTicketPage _page({
  bool canManage = true,
  TicketSalesStatus status = TicketSalesStatus.open,
}) => LiveTicketPage(
  ticketPageId: 4,
  slug: 'existing',
  status: status,
  price: null,
  salesLimit: 30,
  appliedCount: 4,
  paidCount: 2,
  remainingCount: 26,
  canManage: canManage,
  autoClosesAt: DateTime.utc(2032, 6),
  cancelDeadline: DateTime.utc(2032, 5),
  accountOwner: LiveTicketOwner(userId: 5, nickname: '대표', bandNames: ['첫 밴드']),
);

void main() {
  late _PageRepository pages;
  late _SalesRepository sales;
  late ProviderContainer container;

  setUp(() {
    pages = _PageRepository();
    sales = _SalesRepository();
    container = ProviderContainer(
      overrides: [
        liveTicketPageRepositoryProvider.overrideWithValue(pages),
        liveTicketSalesRepositoryProvider.overrideWithValue(sales),
      ],
    );
    addTearDown(container.dispose);
  });

  Finder action(String id) {
    if (id == 'confirm' || id == 'cancel') {
      final buttons = find.descendant(
        of: find.byType(AppDialog),
        matching: find.byType(AppButton),
      );
      return id == 'confirm' ? buttons.last : buttons.first;
    }
    return find.byKey(ValueKey('liveTicketSales_$id'));
  }

  Future<void> mount(
    WidgetTester tester, {
    VoidCallback? onChanged,
    bool overview = false,
    String? performDate = '2032-12-24',
    Future<List<TicketPreviewBand>> Function()? loadPreviewBands,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: overview
                  ? ConcertTicketTab(
                      overview: true,
                      concertId: 3,
                      isHostLeader: true,
                      concertTitle: '한겨울 합동공연',
                      concertPlace: '겨울 공연장',
                      concert: const TicketPreviewConcert(
                        coordinates: (latitude: 37.55, longitude: 126.91),
                      ),
                      venueMap: const SizedBox.expand(),
                      performDate: performDate,
                      startTime: '20:00',
                      applicationUriFor: (slug) =>
                          Uri.https('ticket.example.test', '/t/$slug'),
                      loadPreviewBands: loadPreviewBands,
                    )
                  : Consumer(
                      builder: (_, ref, _) {
                        final state = ref.watch(liveTicketPageProvider(3));
                        final page = state.asData?.value;
                        if (state.isLoading || page == null) {
                          return const SizedBox.shrink();
                        }
                        return LiveTicketSalesControls(
                          concertId: 3,
                          page: page,
                          applicationUri: Uri.https(
                            'ticket.example.test',
                            '/t/${page.slug}',
                          ),
                          onRecreate: (_) async => fail('재개설은 정보 탭에서만 실행한다.'),
                          performDate: performDate,
                          startTime: '20:00',
                          onManagementChanged: onChanged,
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String id) async {
    if (['close', 'pause', 'resume'].contains(id)) await tap(tester, 'manage');
    final finder = action(id);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('계좌 주인은 이름만 보이고 주최 대표자에게도 바꾸는 동작이 없다', (tester) async {
    for (final canManage in [true, false]) {
      pages.page = _page(canManage: canManage);
      container.invalidate(liveTicketPageProvider(3));
      await mount(tester);
      final owner = action('owner');
      expect(
        find.descendant(of: owner, matching: find.textContaining('대표')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: owner, matching: find.byType(InkWell)),
        findsNothing,
      );
      expect(action('manage'), canManage ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('판매 마감 취소와 연속 확인은 각각 0회, 1회 전송한다', (tester) async {
    var changes = 0;
    await mount(tester, onChanged: () => changes++);
    await tap(tester, 'close');
    await tap(tester, 'cancel');
    expect(sales.writes, isEmpty);
    expect(changes, 0);
    await tap(tester, 'close');
    sales.gate = Completer<void>();
    final confirm = action('confirm');
    await tester.ensureVisible(confirm);
    final point = tester.getCenter(confirm);
    await tester.tapAt(point);
    await tester.tapAt(point);
    await tester.pump();
    expect(sales.writes, [TicketSalesAction.close]);
    expect(changes, 1);
    pages.page = _page(status: TicketSalesStatus.closed);
    sales.gate!.complete();
    await tester.pumpAndSettle();
    expect(changes, 2);
    expect(action('recreate'), findsOneWidget);
    expect(action('close'), findsNothing);
  });

  testWidgets('일시중지는 확인 후 전송하고 재개는 서버의 변경된 상태에서만 가능하다', (tester) async {
    await mount(tester);
    await tap(tester, 'pause');
    expect(sales.writes, isEmpty);
    pages.page = _page(status: TicketSalesStatus.paused);
    await tap(tester, 'confirm');
    expect(sales.writes, [TicketSalesAction.pause]);
    pages.page = _page();
    await tap(tester, 'resume');
    expect(sales.writes, [TicketSalesAction.pause, TicketSalesAction.resume]);
  });

  testWidgets('공연이 이미 시작했으면 마감한 페이지의 재생성 진입을 닫는다', (tester) async {
    pages.page = _page(status: TicketSalesStatus.closed);
    await mount(tester, performDate: '2000-01-01');
    expect(action('recreate'), findsNothing);
    expect(sales.drafts, isEmpty);
  });

  testWidgets('입력 중 공연 일정이 해제되면 이전 폼에서 재생성할 수 없다', (tester) async {
    pages.page = _page(status: TicketSalesStatus.closed);
    await mount(tester, overview: true);
    await tap(tester, 'recreate');
    await tap(tester, 'confirm');
    final oldForm = tester.widget<ConcertTicketCreateForm>(
      find.byType(ConcertTicketCreateForm),
    );
    await mount(tester, overview: true, performDate: null);
    expect(find.byType(ConcertTicketCreateForm), findsNothing);
    expect(action('recreate'), findsNothing);
    await oldForm.onSubmit(
      const LiveTicketPageDraft(
        salesLimit: 1,
        bankName: '은행',
        accountNumber: '1234',
        accountHolder: '테스트',
        policyConfirmed: true,
      ),
    );
    expect(sales.drafts, isEmpty);
  });

  testWidgets('재생성은 별도 확인을 거치며 권한 변경 시 폼을 닫는다', (tester) async {
    pages.page = _page(status: TicketSalesStatus.closed);
    await mount(tester, overview: true);
    await tap(tester, 'recreate');
    expect(find.byType(ConcertTicketCreateForm), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppDialog),
        matching: find.textContaining('신청 4매'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(AppDialog),
        matching: find.textContaining('입금 확인 2매'),
      ),
      findsOneWidget,
    );
    await tap(tester, 'confirm');
    final form = tester.widget<ConcertTicketCreateForm>(
      find.byType(ConcertTicketCreateForm),
    );
    expect(form.concertStart, DateTime.utc(2032, 12, 24, 11));
    expect(sales.drafts, isEmpty);
    pages.page = _page(canManage: false);
    container.invalidate(liveTicketPageProvider(3));
    await tester.pumpAndSettle();
    expect(find.byType(ConcertTicketCreateForm), findsNothing);
    expect(sales.drafts, isEmpty);
  });

  testWidgets('마감 페이지에서 새 판매 정보를 제출하면 다시 조회한 판매 상태를 보여 준다', (tester) async {
    pages.page = _page(status: TicketSalesStatus.closed);
    var lineupReads = 0;
    await mount(
      tester,
      overview: true,
      loadPreviewBands: () async {
        lineupReads++;
        return const [TicketPreviewBand(name: '첫 밴드', setlistTotalCount: 0)];
      },
    );
    await tap(tester, 'recreate');
    await tap(tester, 'confirm');

    Finder field(String id) => find.byKey(ValueKey('ticketCreate_$id'));
    final free = field('free');
    await tester.ensureVisible(free);
    await tester.tap(free);
    await tester.pump();
    const fields = {
      'salesLimit': '72',
      'bankName': '테스트 은행',
      'accountNumber': '000-0000',
      'accountHolder': '테스트 예금주',
    };
    for (final entry in fields.entries) {
      final input = find.descendant(
        of: field(entry.key),
        matching: find.byType(EditableText),
      );
      await tester.ensureVisible(input);
      await tester.enterText(input, entry.value);
    }
    Future<void> next() async {
      await tester.ensureVisible(field('next'));
      await tester.pumpAndSettle();
      await tester.tap(field('next'));
      await tester.pumpAndSettle();
    }

    await next();
    await next();
    await tester.ensureVisible(field('contactLink'));
    await tester.enterText(field('contactLink'), 'https://example.com/contact');
    await tester.ensureVisible(field('policy'));
    await tester.tap(field('policy'));
    await tester.pump();
    await next();
    expect(sales.drafts, isEmpty);
    expect(find.text('한겨울 합동공연'), findsOneWidget);
    expect(find.textContaining('겨울 공연장'), findsOneWidget);
    expect(lineupReads, 1);
    pages.page = _page(status: TicketSalesStatus.paused);
    await tester.ensureVisible(field('submit'));
    await tester.tap(field('submit'));
    await tester.pumpAndSettle();
    expect(sales.drafts.single.salesLimit, 72);
    expect(sales.drafts.single.price, isNull);
    await tap(tester, 'manage');
    expect(action('resume'), findsOneWidget);
    expect(action('recreate'), findsNothing);
  });
}
