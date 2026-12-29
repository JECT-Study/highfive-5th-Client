import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/sdk/image_gallery.dart';
import 'package:highfive/core/sdk/link_opener.dart';
import 'package:highfive/core/sdk/share_sheet.dart';
import 'package:highfive/features/entry/data/repositories/live_entry_repository.dart';
import 'package:highfive/features/entry/data/services/live_entry_service.dart';
import 'package:highfive/features/entry/presentation/providers/live_entry_providers.dart';
import 'package:highfive/features/entry/presentation/widgets/ended_entry_summary.dart';
import 'package:highfive/features/ticketing/data/repositories/booking_management_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_page_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/data/services/booking_management_service.dart';
import 'package:highfive/features/ticketing/data/services/live_ticket_page_service.dart';
import 'package:highfive/features/ticketing/data/services/live_ticket_sales_service.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/presentation/providers/booking_management_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_page_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_sales_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/live_ticket_page_view_model.dart';
import 'package:highfive/features/ticketing/presentation/views/concert_ticket_tab.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_application_link.dart';
import 'package:highfive/features/ticketing/presentation/widgets/concert_ticket_create_form.dart';
import 'package:highfive/features/ticketing/presentation/widgets/live_ticket_sales_controls.dart';
import 'package:highfive/features/ticketing/models/ticket_preview_concert.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_bottom_sheet.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/app_chip.dart';

import '../../../../helpers/concert_http_adapter.dart';
import '../../../../support/capture.dart';

final _draft = LiveTicketPageDraft(
  price: null,
  salesLimit: 30,
  bankName: '테스트 은행',
  accountNumber: '000-000',
  accountHolder: '테스트',
  contactLink: 'https://example.test/contact',
  policyConfirmed: true,
);

const _pageTitle = '테스트 공연';

Map<String, Object?> _page() => {
  'ticketPageId': 9,
  'slug': 'show',
  'status': 'SELLING',
  'price': null,
  'free': true,
  'salesLimit': 30,
  'remainingCount': 25,
  'appliedCount': 5,
  'paidCount': 3,
  'autoClosesAt': '2030-02-17T18:00:00',
  'cancelDeadline': '2030-02-16T17:00:00',
  'accountOwner': null,
  'canManage': true,
  'contact': {'phone': null, 'link': 'https://example.test/contact'},
  'account': {
    'bankName': '테스트',
    'accountNumber': '000-000',
    'accountHolder': '테스트',
  },
  'concert': {
    'title': _pageTitle,
    'genres': [],
    'teams': [],
    'performDate': '2030-02-17',
    'startTime': '18:00:00',
  },
};

class _Opener extends LinkOpener {
  final opened = <String>[];
  bool available = true;
  @override
  Future<bool> openWeb(String url) async {
    opened.add(url);
    return available;
  }
}

class _Gallery extends ImageGallery {
  late final saved = Completer<Uint8List>();
  int saves = 0;

  @override
  Future<ImageSaveResult> savePng(
    Uint8List bytes, {
    required String name,
  }) async {
    saves++;
    saved.complete(bytes);
    return ImageSaveResult.saved;
  }
}

class _Share extends ShareSheet {
  late final image = Completer<Uint8List>();
  Rect? imageOrigin;

  @override
  Future<void> sharePng(Uint8List png, {Rect? origin}) async {
    imageOrigin = origin;
    image.complete(png);
  }

  final messages = <String>[];
  final origins = <Rect?>[];
  @override
  Future<void> shareText(String text, {Rect? origin}) async {
    messages.add(text);
    origins.add(origin);
  }
}

class _Harness {
  _Harness(this.adapter) {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter;
    addTearDown(() => dio.close(force: true));
    container = ProviderContainer(
      overrides: [
        ticketImageGalleryProvider.overrideWithValue(gallery),
        ticketLinkOpenerProvider.overrideWithValue(opener),
        ticketShareSheetProvider.overrideWithValue(share),
        liveEntryRepositoryProvider.overrideWithValue(
          LiveEntryRepository(LiveEntryService(dio)),
        ),
        liveTicketSalesRepositoryProvider.overrideWithValue(
          LiveTicketSalesRepository(LiveTicketSalesService(dio)),
        ),
        bookingManagementRepositoryProvider.overrideWithValue(
          BookingManagementRepository(BookingManagementService(dio)),
        ),
        liveTicketPageRepositoryProvider.overrideWithValue(
          RemoteLiveTicketPageRepository(LiveTicketPageService(dio)),
        ),
      ],
    );
    addTearDown(container.dispose);
  }

  final gallery = _Gallery();
  final opener = _Opener();
  final share = _Share();
  final ConcertHttpAdapter adapter;
  late final ProviderContainer container;

  Future<void> render(
    WidgetTester tester, {
    bool host = true,
    bool ended = false,
    bool overview = false,
    String? date = '2030-02-17',
    double? latitude = 37.55,
    bool configured = true,
    VoidCallback? onEditConcert,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: capturable(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.appDefault,
            home: Scaffold(
              body: SingleChildScrollView(
                child: ConcertTicketTab(
                  applicationUriFor: (slug) => AppRoutes.ticketApplicationUri(
                    'ticket.example.test',
                    slug,
                  ),
                  concertTitle: '소음공장 합동공연',
                  concertPlace: '작은 극장',
                  concert: TicketPreviewConcert(
                    address: '서울 마포구 예시로 10',
                    coordinates: latitude == null
                        ? null
                        : (latitude: latitude, longitude: 126.91),
                  ),
                  venueMap: latitude == null || !configured
                      ? null
                      : SizedBox.expand(key: UniqueKey()),
                  onEditConcert: onEditConcert,
                  concertId: 7,
                  isHostLeader: host,
                  overview: overview,
                  endedEntrySummary: ended
                      ? const EndedEntrySummary(concertId: 7)
                      : null,
                  performDate: date,
                  startTime: '18:00:00',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

void main() {
  final start = find.byKey(const ValueKey('concertTicket_start'));
  final retry = find.byKey(const ValueKey('concertTicket_retry'));
  final published = find.byKey(const ValueKey('concertTicket_published'));
  final tools = find.byKey(const ValueKey('concertTicket_tools'));
  final search = find.byKey(const ValueKey('live_booking_search'));
  // QR 진입점은 공연 당일 홈이다. 여기서는 링크 패널 자체를 판매 카드와 같은 주소로 검증한다.
  Future<void> openQr(WidgetTester tester, _Harness h) async {
    final page = h.container.read(liveTicketPageProvider(7)).requireValue!;
    unawaited(
      showAppBottomSheet<void>(
        tester.element(find.byType(ConcertTicketTab)),
        scrollable: true,
        builder: (_) => TicketApplicationLinkPanel(
          uri: AppRoutes.ticketApplicationUri(
            'ticket.example.test',
            page.slug,
          )!,
          page: page,
          concertTitle: page.concertTitle,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  ResponseBody emptyBookings() => concertResponse({
    'canManagePayment': false,
    'canViewPhone': false,
    'bookings': [],
    'counts': {},
  });
  final form = find.byType(ConcertTicketCreateForm);
  ResponseBody missing() =>
      concertResponse(null, status: 404, code: 'TICKET_001');

  testWidgets('티켓 관리에서 더보기 없이 필터를 끝까지 넘기고 팀별 입금액과 취소분을 확인한다', (tester) async {
    usePhoneSize(tester, width: 375, height: 812);
    Map<String, int> amount(int value, int canceled) => {
      'amount': value,
      'canceledAmount': canceled,
      'canceledQuantity': canceled == 0 ? 0 : 1,
    };
    final h = _Harness(
      ConcertHttpAdapter((request) {
        return switch (request.path.split('/').last) {
          'ticket-page' => concertResponse(_page()),
          'bookings' => emptyBookings(),
          'summary' => concertResponse({
            'total': amount(45000, 7000),
            'bands': [
              {
                'bandId': 11,
                'bandName': '동명 밴드',
                'amount': amount(30000, 3000),
              },
              {
                'bandId': 12,
                'bandName': '동명 밴드',
                'amount': amount(10000, 4000),
              },
            ],
            'none': amount(5000, 0),
          }),
          _ => throw StateError('예상하지 않은 요청'),
        };
      }),
    );
    await h.render(tester);
    expect(tools, findsNothing);
    final summary = find.byKey(const ValueKey('live_booking_summary'));
    Finder value(String text) => find.descendant(
      of: summary,
      matching: find.textContaining(text, findRichText: true),
    );
    Future<void> choose(String key) async {
      await tester.tap(find.byKey(const ValueKey('live_booking_band_picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('live_booking_band_$key')));
      await tester.pumpAndSettle();
    }

    expect(value('45,000'), findsOneWidget);
    await capture(tester, 'ticket-roster-empty');
    await choose('11');
    expect(value('30,000'), findsOneWidget);
    expect(value('3,000원'), findsOneWidget);
    await capture(tester, 'ticket-roster-filtered');
    expect(value('45,000'), findsNothing);
    await choose('12');
    expect(value('10,000'), findsOneWidget);
    expect(value('4,000원'), findsOneWidget);
    await choose('none');
    expect(value('5,000'), findsOneWidget);
    expect(value('4,000원'), findsNothing);
    await choose('all');
    expect(value('45,000'), findsOneWidget);
    expect(value('7,000원'), findsOneWidget);
    final refresh = find.byKey(const ValueKey('live_booking_refresh'));
    await tester.drag(
      find.byKey(const ValueKey('live_booking_band_picker')),
      const Offset(-700, 0),
    );
    await tester.pumpAndSettle();
    expect(refresh.hitTestable(), findsOneWidget);
    await capture(tester, 'ticket-roster-filters-end');
    expect(tester.getTopRight(refresh).dx, closeTo(375 - 20, .01));
    expect(h.adapter.requests, hasLength(3));
  });

  testWidgets('보기·복사·공유·QR이 모두 현재 공연의 공개 주소를 사용한다', (tester) async {
    usePhoneSize(tester, width: 375, height: 812);
    var slug = 'first-page';
    var status = 'SELLING';
    const zero = {'amount': 0, 'canceledAmount': 0, 'canceledQuantity': 0};
    final h = _Harness(
      ConcertHttpAdapter((req) {
        if (req.path.endsWith('/bookings')) return emptyBookings();
        if (req.path.endsWith('/summary')) {
          return concertResponse({'total': zero, 'none': zero, 'bands': []});
        }
        return concertResponse({..._page(), 'slug': slug, 'status': status});
      }),
    );
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    Future<void> tap(String name) async {
      final item = find.byKey(ValueKey(name));
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    await h.render(tester, overview: true);
    const address = 'https://ticket.example.test/t/first-page';
    await tap('concertTicket_view');
    await tap('concertTicket_share');
    expect(h.opener.opened, [address]);
    expect(h.share.messages, [address]);
    expect(h.share.origins.single?.isEmpty, isFalse);
    await openQr(tester, h);
    final panel = find.byType(TicketApplicationLinkPanel);
    expect(panel, findsOneWidget);
    expect(
      tester.widget<TicketApplicationLinkPanel>(panel).uri.toString(),
      address,
    );
    expect(
      tester.widget<TicketApplicationLinkPanel>(panel).concertTitle,
      _pageTitle,
    );
    expect(find.byKey(const ValueKey('ticketLink_qr')), findsOneWidget);
    // 시안의 동작은 복사·QR 저장·공유뿐이다. 링크 공유와 닫기 버튼을 따로 두지 않는다.
    expect(
      find
          .descendant(of: panel, matching: find.byType(AppButton))
          .evaluate()
          .map((element) => element.widget.key),
      unorderedEquals(const [
        ValueKey('ticketLink_copy'),
        ValueKey('ticketLink_saveImage'),
        ValueKey('ticketLink_shareImage'),
      ]),
    );
    // 화면에는 스킴을 뺀 주소를 보이고 복사·열기에는 전체 주소를 쓴다.
    expect(find.text(address), findsNothing);
    expect(find.text('ticket.example.test/t/first-page'), findsOneWidget);
    await capture(tester, 'ticket-qr');
    await tap('ticketLink_copy');
    expect(copied, address);
    await tap('ticketLink_open');
    expect(h.opener.opened, [address, address]);
    expect(h.share.messages, [address]);
    // 닫기 버튼 대신 시스템 뒤로 가기가 시트 하나만 닫고 아래 화면은 남긴다.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(panel, findsNothing);
    final base = tester.element(find.byType(ConcertTicketTab));
    expect(ModalRoute.of(base)?.isCurrent, isTrue);
    slug = 'new-page';
    status = 'PAUSED';
    h.container.invalidate(liveTicketPageProvider(7));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await h.render(tester, overview: true);
    await tap('concertTicket_view');
    await tap('concertTicket_share');
    expect(h.opener.opened.last, 'https://ticket.example.test/t/new-page');
    expect(h.share.messages.last, h.opener.opened.last);

    status = 'CLOSED';
    h.container.invalidate(liveTicketPageProvider(7));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('concertTicket_share')), findsNothing);
    await tap('concertTicket_view');
    expect(h.opener.opened, hasLength(4));
    expect(h.adapter.requests.where((r) => r.method != 'GET'), isEmpty);
    expect(h.adapter.requests.where((r) => r.path.endsWith('/phone')), isEmpty);
  });

  testWidgets('열어 둔 판매 카드는 마감 시각이 지나면 GET만 다시 호출해 서버 마감을 반영한다', (tester) async {
    final closes = DateTime.now().toUtc().add(
      const Duration(hours: 9, minutes: 30),
    );
    var reads = 0;
    final h = _Harness(
      ConcertHttpAdapter((req) {
        if (req.path.endsWith('/summary')) {
          const zero = {
            'amount': 0,
            'canceledAmount': 0,
            'canceledQuantity': 0,
          };
          return concertResponse({'total': zero, 'none': zero, 'bands': []});
        }
        reads++;
        return concertResponse({
          ..._page(),
          'autoClosesAt': closes.toIso8601String().replaceFirst('Z', ''),
          'status': reads == 1 ? 'PAUSED' : 'CLOSED',
        });
      }),
    );
    await h.render(tester, overview: true);
    expect(reads, 1);
    expect(
      find.byKey(const ValueKey('liveTicketSales_manage')),
      findsOneWidget,
    );
    await tester.pump(const Duration(minutes: 29));
    expect(reads, 1);
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
    expect(reads, 2);
    expect(find.byKey(const ValueKey('liveTicketSales_manage')), findsNothing);
    await tester.pump(const Duration(hours: 1));
    expect(reads, 2);
    expect(h.adapter.requests.every((r) => r.method == 'GET'), isTrue);
  });

  testWidgets('QR 사진 저장과 이미지 공유는 같은 PNG를 사용하고 저장을 중복 실행하지 않는다', (tester) async {
    usePhoneSize(tester);
    final h = _Harness(ConcertHttpAdapter((req) => concertResponse(_page())));
    await h.render(tester, overview: true);
    await openQr(tester, h);

    Future<Uint8List> export(
      String id,
      Completer<Uint8List> Function() result,
    ) async {
      final button = find.byKey(ValueKey(id));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      final press = tester.widget<AppButton>(button).onPressed!;
      final image = await tester.runAsync(() async {
        final data = result().future;
        press();
        press();
        return data.timeout(const Duration(seconds: 10));
      });
      await tester.pumpAndSettle();
      return image!;
    }

    final saved = await export('ticketLink_saveImage', () => h.gallery.saved);
    expect(h.gallery.saves, 1);
    expect(saved.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final header = ByteData.sublistView(saved);
    expect(header.getUint32(16), 960);
    expect(header.getUint32(20), 960);
    expect(h.share.imageOrigin, isNull);
    final shared = await export('ticketLink_shareImage', () => h.share.image);
    expect(shared, orderedEquals(saved));
    expect(h.share.imageOrigin?.isEmpty, isFalse);
    expect(h.share.messages, isEmpty);
    expect(h.gallery.saves, 1);
    expect(h.adapter.requests.every((r) => r.method == 'GET'), isTrue);
  });

  testWidgets('재조회한 주소가 잘못되면 열기·공유·QR을 막고 관리 기능은 유지한다', (tester) async {
    final h = _Harness(
      ConcertHttpAdapter(
        (req) => concertResponse({..._page(), 'slug': '../wrong'}),
      ),
    );
    await h.render(tester, overview: true);
    for (final key in ['concertTicket_view', 'concertTicket_share']) {
      expect(
        tester.widget<AppButton>(find.byKey(ValueKey(key))).onPressed,
        isNull,
      );
    }
    expect(find.byKey(const ValueKey('concertTicket_qr')), findsNothing);
    expect(
      find.byKey(const ValueKey('liveTicketSales_manage')),
      findsOneWidget,
    );
    await h.render(tester);
    expect(tools, findsNothing);
    expect(find.byKey(const ValueKey('concertTicket_qr')), findsNothing);
    expect(h.opener.opened, isEmpty);
  });

  testWidgets('개설 직후 독립 화면에서 주소를 안내하고 돌아가면 바로 명단을 표시한다', (tester) async {
    usePhoneSize(tester, width: 375, height: 812);
    var created = false;
    final h = _Harness(
      ConcertHttpAdapter((r) {
        if (r.method == 'POST') {
          created = true;
          return concertResponse({
            'ticketPageId': 9,
            'slug': 'created',
            'created': true,
          }, status: 201);
        }
        if (r.path.endsWith('/bookings')) return emptyBookings();
        return created
            ? concertResponse({..._page(), 'slug': 'created'})
            : missing();
      }),
    );
    await h.render(tester);
    await capture(tester, 'ticket-before');
    await tester.tap(start);
    await tester.pumpAndSettle();
    await capture(tester, 'ticket-pricing');
    final deadline = find.byKey(const ValueKey('ticketCreate_cancelTime'));
    await tester.ensureVisible(deadline);
    await tester.pumpAndSettle();
    await tester.tap(deadline);
    await tester.pumpAndSettle();
    await capture(tester, 'ticket-deadline');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    tester.widget<ConcertTicketCreateForm>(form).onSubmit(_draft);
    await tester.pumpAndSettle();
    final panel = find.byType(TicketApplicationLinkPanel);
    expect(tester.widget<TicketApplicationLinkPanel>(panel).created, isTrue);
    expect(tester.widget<TicketApplicationLinkPanel>(panel).uri.pathSegments, [
      't',
      'created',
    ]);
    await capture(tester, 'ticket-created');
    // 개설 완료 화면은 링크 공유와 돌아가기를 그대로 둔다.
    final share = find.byKey(const ValueKey('ticketLink_share'));
    await tester.ensureVisible(share);
    await tester.pumpAndSettle();
    await tester.tap(share);
    await tester.pumpAndSettle();
    expect(h.share.messages, ['https://ticket.example.test/t/created']);
    expect(h.share.origins.single?.isEmpty, isFalse);
    final close = find.byKey(const ValueKey('ticketLink_close'));
    await tester.ensureVisible(close);
    await tester.pumpAndSettle();
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(published, findsNothing);
    expect(search, findsOneWidget);
    expect(h.adapter.requests.where((r) => r.method == 'POST'), hasLength(1));
  });

  testWidgets('종료 공연은 서버가 집계한 수량과 금액, 입장만 조회하고 관리 명령을 닫는다', (tester) async {
    final amount = {
      'amount': 45000,
      'canceledAmount': 0,
      'canceledQuantity': 0,
    };
    final h = _Harness(
      ConcertHttpAdapter(
        (request) => switch (request.path.split('/').last) {
          'ticket-page' => concertResponse(_page()),
          'summary' => concertResponse({
            'total': amount,
            'bands': [
              {'bandId': 7, 'bandName': '합주 팀', 'amount': amount},
            ],
            'none': {...amount, 'amount': 0},
          }),
          'status' => concertResponse({
            'confirmedCount': 3,
            'enteredCount': 2,
            'salesLimit': 30,
            'overLimit': false,
          }),
          _ => throw StateError('예상하지 않은 요청'),
        },
      ),
    );
    await h.render(tester, ended: true);
    expect(find.byKey(const ValueKey('concertTicket_ended')), findsOneWidget);
    expect(find.textContaining('신청 5장'), findsOneWidget);
    final summary = find.byKey(const ValueKey('live_booking_summary'));
    expect(
      find.descendant(of: summary, matching: find.text('합주 팀')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: summary, matching: find.text('45,000원')),
      findsOneWidget,
    );
    expect(find.textContaining('입장 2 / 입금 확인 3명'), findsOneWidget);
    expect(find.byType(LiveTicketSalesControls), findsNothing);
    for (final key in [
      'live_booking_toggle',
      'concertTicket_openEntry',
      'concertTicket_start',
    ]) {
      expect(find.byKey(ValueKey(key)), findsNothing);
    }
    expect(h.adapter.requests.map((r) => r.method), everyElement('GET'));
    expect(
      h.adapter.requests.map((r) => r.path.split('/').last),
      unorderedEquals(['ticket-page', 'summary', 'status']),
    );
  });

  for (final denied in [false, true]) {
    testWidgets('종료 공연의 티켓이 ${denied ? '접근 거절' : '미개설'}이면 집계를 요청하지 않는다', (
      tester,
    ) async {
      final h = _Harness(
        ConcertHttpAdapter(
          (_) => denied
              ? concertResponse(null, status: 403, code: 'AUTH_005')
              : missing(),
        ),
      );
      await h.render(tester, ended: true);
      expect(start, findsNothing);
      expect(find.byKey(const ValueKey('concertTicket_ended')), findsNothing);
      expect(h.adapter.requests.map((r) => r.path), [
        '/api/v1/concerts/7/ticket-page',
      ]);
    });
  }

  testWidgets('종료 공연에서 입장 현황이 거절되면 입장 인원을 표시하지 않는다', (tester) async {
    final h = _Harness(
      ConcertHttpAdapter(
        (r) => r.path.endsWith('/ticket-page')
            ? concertResponse(_page())
            : concertResponse(null, status: 403, code: 'AUTH_005'),
      ),
    );
    await h.render(tester, ended: true);
    expect(find.byKey(const ValueKey('entry_totals')), findsNothing);
    expect(find.byKey(const ValueKey('live_booking_summary')), findsNothing);
    expect(find.byKey(const ValueKey('endedEntry_denied')), findsOneWidget);
  });

  testWidgets('생성 버튼은 주최 대표자가 시작 전 일정을 확정한 공연에서만 열린다', (tester) async {
    final h = _Harness(ConcertHttpAdapter((_) => missing()));
    await h.render(tester, host: false);
    expect(start, findsNothing);
    await h.render(tester, date: null);
    expect(start, findsNothing);
    await h.render(tester, date: '2000-01-01');
    expect(start, findsNothing);
    expect(form, findsNothing);
    await h.render(tester);
    expect(start, findsOneWidget);
    expect(h.adapter.requests.map((r) => r.method), ['GET']);
  });

  testWidgets('주소만 있는 공연은 정보 수정으로 연결하고 지도 설정 누락은 별도로 안내한다', (tester) async {
    final h = _Harness(ConcertHttpAdapter((_) => missing()));
    var edits = 0;
    final edit = find.byKey(const ValueKey('concertTicket_editVenue'));
    await h.render(tester, latitude: null, onEditConcert: () => edits++);
    expect(start, findsNothing);
    await tester.tap(edit);
    expect(edits, 1);
    await h.render(tester, configured: false, onEditConcert: () => edits++);
    expect(edit, findsNothing);
    expect(start, findsNothing);
    expect(
      find.byKey(const ValueKey('concertTicket_mapUnavailable')),
      findsOneWidget,
    );
    expect(h.adapter.requests.map((r) => r.method), ['GET']);
  });

  testWidgets('위치가 없는 마감 공연은 재개설만 차단하고 기존 관객 명단은 유지한다', (tester) async {
    final h = _Harness(
      ConcertHttpAdapter(
        (r) => switch (r.path.split('/').last) {
          'ticket-page' => concertResponse({..._page(), 'status': 'CLOSED'}),
          'bookings' => emptyBookings(),
          'summary' => concertResponse({
            'total': {'amount': 0, 'canceledAmount': 0, 'canceledQuantity': 0},
            'none': {'amount': 0, 'canceledAmount': 0, 'canceledQuantity': 0},
            'bands': [],
          }),
          _ => throw StateError('예상하지 않은 요청'),
        },
      ),
    );
    final recreate = find.byKey(const ValueKey('liveTicketSales_recreate'));
    await h.render(tester, overview: true, latitude: null);
    expect(recreate, findsNothing);
    expect(
      find.byKey(const ValueKey('concertTicket_missingVenue')),
      findsOneWidget,
    );
    await h.render(tester, overview: true);
    expect(recreate, findsOneWidget);
    await h.render(tester, latitude: null);
    expect(search, findsOneWidget);
    expect(tools, findsNothing);
    expect(h.adapter.requests.every((req) => req.method == 'GET'), isTrue);
  });

  testWidgets('같은 위치를 다시 그리면 작성 중인 폼을 유지하고 좌표가 바뀌면 닫는다', (tester) async {
    final h = _Harness(ConcertHttpAdapter((_) => missing()));
    await h.render(tester);
    await tester.tap(start);
    await tester.pumpAndSettle();
    await h.render(tester);
    expect(form, findsOneWidget);
    await h.render(tester, latitude: 37.56);
    expect(form, findsNothing);
    expect(h.adapter.requests.map((r) => r.method), ['GET']);
  });

  testWidgets('작성 중 대표 권한을 잃으면 폼을 닫고 회복해도 입력 상태를 재사용하지 않는다', (tester) async {
    final h = _Harness(ConcertHttpAdapter((_) => missing()));
    await h.render(tester);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(form, findsOneWidget);
    await h.render(tester, host: false);
    expect(form, findsNothing);
    await h.render(tester);
    expect(form, findsNothing);
    expect(start, findsOneWidget);
  });

  testWidgets('참여 권한 거절은 미개설로 표시하지 않고 서버 오류는 조회로만 재시도한다', (tester) async {
    var reads = 0;
    final h = _Harness(
      ConcertHttpAdapter(
        (_) => ++reads == 1
            ? concertResponse(null, status: 500, code: 'COMMON_001')
            : concertResponse(null, status: 403, code: 'AUTH_005'),
      ),
    );
    await h.render(tester);
    expect(retry, findsOneWidget);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    expect(start, findsNothing);
    expect(h.adapter.requests.map((r) => r.method), ['GET', 'GET']);
  });

  testWidgets('대표 권한이 있는 다른 계정으로 전환해도 작성 중인 폼을 넘기지 않는다', (tester) async {
    final first = _Harness(ConcertHttpAdapter((_) => missing()));
    final second = _Harness(ConcertHttpAdapter((_) => missing()));
    await first.render(tester);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(form, findsOneWidget);
    await second.render(tester);
    expect(form, findsNothing);
    expect(start, findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  for (final (status, code) in [(403, 'AUTH_005'), (400, 'TICKET_003')]) {
    testWidgets('서버가 생성 불가($code)로 응답하면 폼과 초안을 닫고 재전송을 막는다', (tester) async {
      final h = _Harness(
        ConcertHttpAdapter(
          (r) => r.method == 'POST'
              ? concertResponse(null, status: status, code: code)
              : missing(),
        ),
      );
      await h.render(tester);
      await tester.tap(start);
      await tester.pumpAndSettle();
      final submit = tester.widget<ConcertTicketCreateForm>(form).onSubmit;
      submit(_draft);
      await tester.pumpAndSettle();
      expect(form, findsNothing);
      expect(
        find.byKey(const ValueKey('concertTicket_createError')),
        findsOneWidget,
      );
      expect(start, findsNothing);
      submit(_draft);
      await tester.pumpAndSettle();
      expect(h.adapter.requests.map((r) => r.method), ['GET', 'POST']);
    });
  }

  testWidgets('생성 뒤 재조회가 실패해도 재시도는 첫 페이지를 재생성하지 않는다', (tester) async {
    var reads = 0;
    final h = _Harness(
      ConcertHttpAdapter((r) {
        if (r.method == 'POST') {
          return concertResponse({
            'ticketPageId': 9,
            'slug': 'show',
            'created': true,
          }, status: 201);
        }
        if (r.path.endsWith('/bookings')) return emptyBookings();
        return switch (++reads) {
          1 => missing(),
          2 => concertResponse(null, status: 500, code: 'COMMON_001'),
          _ => concertResponse(_page()),
        };
      }),
    );
    await h.render(tester);
    await tester.tap(start);
    await tester.pumpAndSettle();
    final submit = tester.widget<ConcertTicketCreateForm>(form).onSubmit;
    submit(_draft);
    submit(_draft);
    await tester.pumpAndSettle();
    expect(retry, findsOneWidget);
    expect(form, findsNothing);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(published, findsNothing);
    expect(search, findsOneWidget);
    expect(h.adapter.requests.map((r) => r.method), [
      'GET',
      'POST',
      'GET',
      'GET',
      'GET', // 명단과 집계를 동시에 조회한다.
      'GET',
    ]);
  });

  testWidgets('게시된 티켓에서 명단을 열어 입금을 확인하면 명단과 상단 수량을 다시 읽는다', (tester) async {
    usePhoneSize(tester);
    var paid = false;
    final h = _Harness(
      ConcertHttpAdapter((request) {
        final info = {
          'amount': paid ? 15000 : 0,
          'canceledAmount': 0,
          'canceledQuantity': 0,
        };
        return switch (request.path.split('/').last) {
          'ticket-page' => concertResponse({
            ..._page(),
            'price': 15000,
            'free': false,
            'paidCount': paid ? 1 : 0,
          }),
          'bookings' => concertResponse({
            'canManagePayment': true,
            'canViewPhone': true,
            'counts': {paid ? 'PAID' : 'PAYMENT_PENDING': 1},
            'bookings': [
              {
                'bookingId': 11,
                'name': '테스트 관객',
                'phoneLast4': '0000',
                'depositorName': '테스트 관객',
                'quantity': 1,
                'status': paid ? 'PAID' : 'PAYMENT_PENDING',
                'payType': 'ONLINE',
                'amount': 15000,
                'appliedAt': '2030-02-12T16:00:00',
              },
            ],
          }),
          'summary' => concertResponse({
            'total': info,
            'none': info,
            'bands': [],
          }),
          'confirm' => (() {
            paid = true;
            return concertResponse({'confirmedCount': 1});
          })(),
          _ => throw StateError('예상하지 않은 요청'),
        };
      }),
    );
    await h.render(tester);
    expect(find.byKey(const ValueKey('live_booking_toggle')), findsNothing);
    expect(published, findsNothing);
    expect(
      h.adapter.requests.map((r) => r.path),
      unorderedEquals([
        '/api/v1/concerts/7/ticket-page',
        '/api/v1/concerts/7/ticket-page/bookings',
        '/api/v1/concerts/7/ticket-page/bookings/summary',
      ]),
    );
    expect(find.byKey(const ValueKey('live_booking_summary')), findsOneWidget);
    expect(search, findsOneWidget);
    Future<void> tap(String key) async {
      final target = find.byKey(ValueKey(key));
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tester.ensureVisible(
      find.byKey(const ValueKey('live_booking_summary')),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<AppChip>(
            find.byKey(const ValueKey('live_booking_filter_online')),
          )
          .selected,
      isTrue,
    );
    await capture(tester, 'bookings');
    await tap('live_booking_select_11');
    await tap('live_booking_confirm');
    expect(h.adapter.requests.where((r) => r.method == 'POST'), isEmpty);
    // 확인 창이 떠 있는 동안에도 명단이 유지되어 처리 버튼을 누르면 요청한다.
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppDialog),
            matching: find.byType(AppButton),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(
      h.adapter.requests.where((r) => r.method == 'POST').single.path,
      '/api/v1/concerts/7/ticket-page/bookings/confirm',
    );
    for (final path in ['ticket-page', 'bookings', 'summary']) {
      expect(
        h.adapter.requests.where((r) => r.path.split('/').last == path),
        hasLength(2),
        reason: path,
      );
    }
    // 입금 확인 전후 모두 같은 방식에 남고, 재확인 대신 확인 취소만 가능하다.
    expect(
      tester
          .widget<AppChip>(
            find.byKey(const ValueKey('live_booking_filter_online')),
          )
          .selected,
      isTrue,
    );
    expect(
      find.byKey(const ValueKey('live_booking_confirmOne_11')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('live_booking_confirm')), findsNothing);
    expect(
      find.byKey(const ValueKey('live_booking_revert_11')),
      findsOneWidget,
    );
    await tap('live_booking_filter_onsite');
    expect(find.byKey(const ValueKey('live_booking_revert_11')), findsNothing);
    expect(h.adapter.requests.where((r) => r.method == 'POST'), hasLength(1));
    expect(h.adapter.requests.where((r) => r.path.endsWith('/phone')), isEmpty);
  });

  testWidgets('판매 권한과 입금 권한은 각각 서버 응답을 따르고 정보 탭에서는 명단을 닫는다', (tester) async {
    final h = _Harness(
      ConcertHttpAdapter((req) {
        final zero = {'amount': 0, 'canceledAmount': 0, 'canceledQuantity': 0};
        return switch (req.path.split('/').last) {
          'ticket-page' => concertResponse({..._page(), 'canManage': false}),
          'bookings' => concertResponse({
            'canManagePayment': true,
            'canViewPhone': false,
            'bookings': [
              {
                'bookingId': 12,
                'name': '무료 관객',
                'phoneLast4': '0000',
                'depositorName': '',
                'quantity': 2,
                'status': 'PAID',
                'payType': 'ONLINE',
                'amount': 0,
                'appliedAt': '2030-02-12T16:00:00',
              },
            ],
            'counts': {'PAID': 1},
          }),
          'summary' => concertResponse({
            'total': zero,
            'none': zero,
            'bands': [],
          }),
          _ => throw StateError('예상하지 않은 요청'),
        };
      }),
    );
    await h.render(tester);
    expect(find.byKey(const ValueKey('liveTicketSales_pause')), findsNothing);
    final summary = find.byKey(const ValueKey('live_booking_summary'));
    expect(summary, findsOneWidget);
    expect(
      tester
          .widget<AppChip>(
            find.byKey(const ValueKey('live_booking_filter_free')),
          )
          .selected,
      isTrue,
    );
    expect(find.byKey(const ValueKey('live_booking_row_12')), findsOneWidget);
    expect(find.byKey(const ValueKey('live_booking_select_all')), findsNothing);
    expect(find.byKey(const ValueKey('live_booking_revert_12')), findsNothing);
    expect(
      find.byKey(const ValueKey('live_booking_confirmOne_12')),
      findsNothing,
    );
    expect(search, findsOneWidget);
    await h.render(tester, overview: true);
    expect(summary, findsNothing);
    expect(search, findsNothing);
    expect(published, findsOneWidget);
    expect(h.adapter.requests.map((r) => r.method), ['GET', 'GET', 'GET']);
  });

  testWidgets('집계 오류는 관객 명단을 유지하고 집계만 다시 조회할 수 있다', (tester) async {
    var attempts = 0;
    final zero = {'amount': 0, 'canceledAmount': 0, 'canceledQuantity': 0};
    final h = _Harness(
      ConcertHttpAdapter((req) {
        if (req.path.endsWith('/bookings')) return emptyBookings();
        if (req.path.endsWith('/summary')) {
          if (++attempts == 1) {
            return concertResponse(null, status: 500, code: 'COMMON_001');
          }
          return concertResponse({'total': zero, 'none': zero, 'bands': []});
        }
        return concertResponse(_page());
      }),
    );
    await h.render(tester);
    final retrySummary = find.byKey(
      const ValueKey('live_booking_summary_retry'),
    );
    expect(published, findsNothing);
    expect(search, findsOneWidget);
    await tester.ensureVisible(retrySummary);
    await tester.tap(retrySummary);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('live_booking_summary')), findsOneWidget);
    expect(
      h.adapter.requests.map((r) => r.path.split('/').last),
      unorderedEquals(['ticket-page', 'bookings', 'summary', 'summary']),
    );
  });

  testWidgets('계정 교체 후 이전 판매 변경의 콜백은 새 계정의 명단에 영향을 주지 않는다', (tester) async {
    final first = _Harness(ConcertHttpAdapter((_) => concertResponse(_page())));
    await first.render(tester);
    final previous = tester
        .widget<LiveTicketSalesControls>(find.byType(LiveTicketSalesControls))
        .onManagementChanged!;
    final zero = {'amount': 0, 'canceledAmount': 0, 'canceledQuantity': 0};
    final second = _Harness(
      ConcertHttpAdapter(
        (req) => switch (req.path.split('/').last) {
          'ticket-page' => concertResponse(_page()),
          'summary' => concertResponse({
            'total': zero,
            'none': zero,
            'bands': [],
          }),
          'bookings' => concertResponse({
            'counts': {},
            'canManagePayment': false,
            'canViewPhone': false,
            'bookings': [],
          }),
          _ => throw StateError('예상하지 않은 요청'),
        },
      ),
    );
    await second.render(tester);
    expect(find.byKey(const ValueKey('live_booking_summary')), findsOneWidget);
    final reads = second.adapter.requests.length;
    previous();
    await tester.pumpAndSettle();
    expect(second.adapter.requests, hasLength(reads));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    previous();
    expect(tester.takeException(), isNull);
  });
}
