import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_page_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/models/live_account_owner_candidates.dart';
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
import 'package:highfive/shared/widgets/app_selection_controls.dart';
import 'package:highfive/shared/widgets/app_bottom_sheet.dart';

class _PageRepository extends Fake implements LiveTicketPageRepository {
  LiveTicketPage page = _page();

  @override
  Future<LiveTicketPage?> fetch(int concertId) async => page;
}

class _SalesRepository extends Fake implements LiveTicketSalesRepository {
  int fetches = 0;
  final writes = <TicketSalesAction>[];
  final owners = <int>[];
  final drafts = <LiveTicketPageDraft>[];
  Completer<void>? gate;
  bool failOwner = false;

  @override
  Future<void> changeSales(int concertId, TicketSalesAction action) async {
    writes.add(action);
    await gate?.future;
  }

  @override
  Future<void> recreate(int concertId, LiveTicketPageDraft draft) async {
    drafts.add(draft);
  }

  @override
  Future<void> changeOwner(int concertId, int userId) async {
    owners.add(userId);
    await gate?.future;
    if (failOwner) throw Exception('권한 이전 실패');
  }

  @override
  Future<LiveAccountOwnerCandidates> candidates(int concertId) async {
    fetches++;
    return const LiveAccountOwnerCandidates(
      currentOwnerUserId: 5,
      bands: [
        LiveAccountOwnerBand(
          id: 1,
          name: '첫 밴드',
          members: [
            LiveAccountOwnerMember(id: 5, nickname: '대표'),
            LiveAccountOwnerMember(
              id: 7,
              nickname: '팀원',
              positions: ['보컬'],
              otherBandNames: ['둘째 밴드'],
            ),
          ],
        ),
        LiveAccountOwnerBand(
          id: 2,
          name: '둘째 밴드',
          members: [
            LiveAccountOwnerMember(
              id: 7,
              nickname: '팀원',
              otherBandNames: ['첫 밴드'],
            ),
          ],
        ),
      ],
    );
  }
}

LiveTicketPage _page({
  bool canManage = true,
  int ownerId = 5,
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
  accountOwner: LiveTicketOwner(
    userId: ownerId,
    nickname: ownerId == 5 ? '대표' : '팀원',
    bandNames: ['첫 밴드'],
  ),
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

  testWidgets('참여자에게 담당자만 보이고 후보 조회는 발생하지 않는다', (tester) async {
    pages.page = _page(canManage: false);
    await mount(tester);
    expect(action('owners'), findsNothing);
    expect(action('pause'), findsNothing);
    expect(action('close'), findsNothing);
    expect(find.textContaining('대표'), findsOneWidget);
    expect(sales.fetches, 0);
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

  testWidgets('팀별 후보에서 현 담당자는 비활성이고 교체는 확인 후 전송한다', (tester) async {
    await mount(tester);
    expect(sales.fetches, 0);
    await tap(tester, 'owners');
    await tester.pumpAndSettle();
    expect(sales.fetches, 1);
    expect(find.byType(AppBottomSheet), findsOneWidget);
    AppRadio radio(String id) => tester.widget<AppRadio>(
      find.descendant(of: action(id), matching: find.byType(AppRadio)),
    );
    expect(radio('owner_1_5').onTap, isNull);
    expect(action('owner_2_7'), findsNothing);
    expect(tester.widget<AppButton>(action('confirmOwner')).onPressed, isNull);
    await tap(tester, 'owner_1_7');
    expect(radio('owner_1_7').selected, isTrue);
    await tap(tester, 'band_2');
    expect(action('owner_1_7'), findsNothing);
    expect(radio('owner_2_7').selected, isTrue);
    await tap(tester, 'confirmOwner');
    expect(find.byType(AppDialog), findsOneWidget);
    expect(sales.owners, isEmpty);
    await tap(tester, 'cancel');
    expect(radio('owner_2_7').selected, isTrue);
    await tap(tester, 'confirmOwner');
    pages.page = _page(ownerId: 7);
    await tap(tester, 'confirm');
    expect(sales.owners, [7]);
    expect(find.byType(AppBottomSheet), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('지정 실패를 성공으로 알리지 않고 쓰기를 자동 재시도하지 않는다', (tester) async {
    sales.failOwner = true;
    await mount(tester);
    await tap(tester, 'owners');
    await tap(tester, 'owner_1_7');
    await tap(tester, 'confirmOwner');
    await tap(tester, 'confirm');
    expect(sales.owners, [7]);
    expect(find.byType(AppBottomSheet), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(action('owners'), findsOneWidget);
  });

  testWidgets('공연이 이미 시작했으면 마감한 페이지의 재생성 진입을 닫는다', (tester) async {
    pages.page = _page(status: TicketSalesStatus.closed);
    await mount(tester, performDate: '2000-01-01');
    expect(action('recreate'), findsNothing);
    expect(action('owners'), findsOneWidget);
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

  testWidgets('재생성은 별도 확인을 거치며 권한 변경 시 폼과 후보를 닫는다', (tester) async {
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
    expect(action('owners'), findsNothing);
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

  testWidgets('권한이 사라지면 열어 둔 계좌 주인 확인도 사라진다', (tester) async {
    await mount(tester);
    await tap(tester, 'owners');
    await tester.pumpAndSettle();
    await tap(tester, 'owner_1_7');
    await tap(tester, 'confirmOwner');
    expect(find.byType(AppDialog), findsOneWidget);
    pages.page = _page(canManage: false);
    container.invalidate(liveTicketPageProvider(3));
    await tester.pumpAndSettle();
    expect(action('confirmOwner'), findsNothing);
    expect(action('owner_1_7'), findsNothing);
    expect(find.byType(AppDialog), findsNothing);
    expect(find.byType(AppBottomSheet), findsNothing);
    expect(sales.owners, isEmpty);
  });
}
