import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/entry/data/repositories/live_entry_repository.dart';
import 'package:highfive/features/entry/models/live_entry.dart';
import 'package:highfive/features/entry/presentation/providers/live_entry_providers.dart';
import 'package:highfive/features/entry/presentation/views/live_concert_entry_view.dart';
import 'package:highfive/features/entry/presentation/widgets/live_entry_scanner.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/my_concerts_providers.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_bottom_sheet.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_icon.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/app_selection_controls.dart';
import 'package:highfive/shared/widgets/app_tag.dart';
import 'package:highfive/shared/widgets/qr/qr_detail_row.dart';
import 'package:highfive/shared/widgets/qr/qr_list_card.dart';
import 'package:highfive/shared/widgets/show/show_meta_text.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../support/capture.dart';

class _Repository implements LiveEntryRepository {
  bool denyStatus = false;
  bool failNextStatus = false;
  bool denySearch = false;
  bool loseReceipt = false;
  bool onsite = false;
  int? onsiteAmount = 24000;
  String bookingStatus = 'PAID';
  bool overLimit = false;
  String? scanFailure;
  String? bookingFailure;
  final remainingByBooking = <int, int>{};
  final statusReads = <int>[];
  final searches = <String>[];
  final admissions = <(int, int)>[];
  final scans = <String>[];

  LiveEntryGuest guest(int id, {int? remaining}) => LiveEntryGuest(
    bookingId: id,
    name: '한별',
    depositorName: '한별',
    phoneLast4: id == 31 ? '0310' : '0420',
    quantity: 2,
    remainingCount: remaining,
    status: onsite && remaining == null ? 'ONSITE' : bookingStatus,
    amount: onsite ? onsiteAmount : null,
  );

  @override
  Future<LiveEntryStatus> status(int concertId) async {
    statusReads.add(concertId);
    if (failNextStatus) {
      failNextStatus = false;
      throw const NetworkException();
    }
    if (denyStatus) throw const ApiException(statusCode: 403);
    return LiveEntryStatus(
      confirmedCount: 4,
      enteredCount: admissions.length + scans.length,
      salesLimit: 4,
      overLimit: overLimit,
    );
  }

  @override
  Future<List<LiveEntryGuest>> search(int concertId, String name) async {
    searches.add(name);
    if (denySearch) throw const ApiException(statusCode: 403);
    if (name == '0000') return [];
    return [
      for (final id in [31, 42]) guest(id, remaining: remainingByBooking[id]),
    ];
  }

  @override
  Future<LiveEntryReceipt> enterBooking(int concertId, int bookingId) async {
    admissions.add((concertId, bookingId));
    if (loseReceipt) throw const NetworkException();
    if (bookingFailure case final code?) {
      throw ApiException(statusCode: 409, code: code);
    }
    final remaining = onsite ? 1 : 0;
    remainingByBooking[bookingId] = remaining;
    return LiveEntryReceipt(
      guest: guest(bookingId, remaining: remaining),
      enteredAt: '2026-12-07T16:30:00',
    );
  }

  @override
  Future<LiveEntryReceipt> scan(int concertId, String token) async {
    scans.add(token);
    if (loseReceipt) throw const NetworkException();
    if (scanFailure case final code?) {
      throw ApiException(statusCode: 409, code: code);
    }
    return const LiveEntryReceipt(
      guest: LiveEntryGuest(
        bookingId: 84,
        name: '여름',
        phoneLast4: '0123',
        quantity: 3,
        remainingCount: 2,
        status: 'ENTERED',
        invitedBandName: '한밤밴드',
      ),
      enteredAt: '2026-12-07T19:45:00',
    );
  }
}

// 카메라가 없는 테스트 환경에서 권한 거절 후에도 스캐너를 닫고 다시 열 수 있다.
class _DeniedCamera extends MobileScannerPlatform {
  @override
  Stream<BarcodeCapture> get barcodesStream => const Stream.empty();
  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();
  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();

  @override
  Future<MobileScannerViewAttributes> start(StartOptions options) async =>
      throw const MobileScannerException(
        errorCode: MobileScannerErrorCode.permissionDenied,
      );
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

Finder _key(String name) => find.byKey(ValueKey('live_entry_$name'));

List<QrListCardRow> _receiptRows(WidgetTester tester) => tester
    .widget<QrListCard>(
      find.descendant(of: _key('receipt'), matching: find.byType(QrListCard)),
    )
    .rows;

Future<void> _open(
  WidgetTester tester,
  _Repository repository, {
  VoidCallback? onClose,
  Widget? concertInfo,
}) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  usePhoneSize(tester);
  await tester.pumpWidget(
    capturable(
      ProviderScope(
        overrides: [liveEntryRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.appDefault,
          home: LiveConcertEntryView(
            concertId: 17,
            onClose: onClose,
            concertInfo: concertInfo,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _search(WidgetTester tester) async {
  await _tap(tester, _key('scanner_search'));
  await tester.enterText(find.byType(TextField), '한별');
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
}

Future<void> _select(WidgetTester tester, int bookingId) =>
    _tap(tester, _key('guest_$bookingId'));

void main() {
  setUp(() {
    final original = MobileScannerPlatform.instance;
    MobileScannerPlatform.instance = _DeniedCamera();
    addTearDown(() => MobileScannerPlatform.instance = original);
  });

  testWidgets('공연에서 입장을 열면 권한 확인 뒤 QR 화면이 바로 나오고 명단 검색은 분리된다', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    expect(repository.statusReads, [17]);
    expect(find.byType(LiveEntryScanner), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(_key('refresh'), findsNothing);
    await _tap(tester, _key('scanner_search'));
    expect(find.byType(LiveEntryScanner), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    await _tap(tester, _key('search_back'));
    expect(find.byType(LiveEntryScanner), findsOneWidget);
    expect(repository.scans, isEmpty);
    expect(repository.admissions, isEmpty);
  });

  testWidgets('이름 검색 중 키보드 위에 입력 칸이 보이고 검색 후 관객을 선택할 수 있다', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    await _tap(tester, _key('scanner_search'));
    final input = find.byType(TextField);
    await tester.enterText(input, '한별');
    const screen = Size(404, 568);
    const keyboard = 300.0;
    addTearDown(tester.view.reset);
    tester.view
      ..physicalSize = screen
      ..viewPadding = const FakeViewPadding(top: 24, right: 84, bottom: 34)
      ..padding = const FakeViewPadding(top: 24, right: 84)
      ..viewInsets = const FakeViewPadding(bottom: keyboard);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(input.hitTestable(), findsOneWidget);
    final prefix = find.descendant(of: input, matching: find.byType(AppIcon));
    expect(tester.widget<AppIcon>(prefix).icon, AppIcons.search);
    expect(
      tester.getRect(prefix).right,
      lessThan(tester.getRect(find.byType(EditableText)).left),
    );
    expect(
      tester.getRect(input).bottom,
      lessThanOrEqualTo(screen.height - keyboard),
    );
    expect(tester.getRect(input).right, lessThanOrEqualTo(screen.width - 84));
    await tester.testTextInput.receiveAction(TextInputAction.search);
    tester.view
      ..resetViewInsets()
      ..padding = const FakeViewPadding(top: 24, right: 84, bottom: 34);
    await tester.pumpAndSettle();
    expect(repository.searches, ['한별']);
    await _select(tester, 42);
    expect(repository.admissions, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('판매 한도 초과 시 스캔 위에 경고를 유지하고 검색 버튼도 누를 수 있다', (tester) async {
    final repository = _Repository()..overLimit = true;
    await _open(tester, repository);
    usePhoneSize(tester, width: 320, height: 568);
    await tester.pumpAndSettle();
    expect(
      tester.widget<AppNotice>(find.byType(AppNotice)).type,
      AppNoticeType.warning,
    );
    expect(_key('scanner_search').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('이미 처리된 신청의 잔여 매수가 없으면 입장 가능 배지를 추정하지 않는다', (tester) async {
    final repository = _Repository()..bookingStatus = 'ENTERED';
    await _open(tester, repository);
    await _search(tester);
    final badge = tester.widget<AppTag>(
      find.descendant(of: _key('guest_31'), matching: find.byType(AppTag)),
    );
    expect(badge.backgroundColor, isNull);
    await _select(tester, 31);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_key('selected'), findsNothing);
    expect(_key('guest_31'), findsOneWidget);
    expect(repository.admissions, isEmpty);
  });

  testWidgets('입금 대기 신청은 상세만 열고 입장 명령을 노출하지 않는다', (tester) async {
    final repository = _Repository()..bookingStatus = 'PAYMENT_PENDING';
    await _open(tester, repository);
    await _search(tester);
    await _select(tester, 31);
    expect(_key('selected'), findsOneWidget);
    expect(_key('confirm'), findsNothing);
    await _tap(tester, _key('cancel'));
    expect(repository.admissions, isEmpty);
  });

  testWidgets('입장 화면의 주기 조회는 앱 배경에서 멈추고 복귀하면 최신 현황을 읽는다', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final repository = _Repository();
    await _open(tester, repository);
    const refreshInterval = Duration(seconds: 30);
    await tester.pump(refreshInterval);
    expect(repository.statusReads, [17, 17]);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(refreshInterval);
    expect(repository.statusReads, [17, 17]);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(repository.statusReads, [17, 17, 17]);
    expect(repository.admissions, isEmpty);
    expect(repository.scans, isEmpty);
  });

  testWidgets('현황 권한을 잃으면 이전에 조회한 관객과 모든 입장 도구가 사라진다', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    await _search(tester);
    expect(find.byType(QrDetailRow), findsNWidgets(2));
    await _select(tester, 31);
    expect(_key('selected'), findsOneWidget);
    repository.denyStatus = true;
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(_key('selected'), findsNothing);
    expect(find.byType(LiveEntryScanner), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(QrDetailRow), findsNothing);
    expect(repository.admissions, isEmpty);
  });

  testWidgets('명단만 거절되면 현황을 다시 확인하고 QR 입장만 제공한다', (tester) async {
    final repository = _Repository()..denySearch = true;
    await _open(tester, repository);
    await _search(tester);
    expect(repository.statusReads, [17, 17]);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(QrDetailRow), findsNothing);
    expect(find.byType(LiveEntryScanner), findsOneWidget);
    expect(_key('scanner_search'), findsNothing);
    expect(repository.admissions, isEmpty);
  });

  testWidgets('동명이인을 연락처로 확인하고 다시 선택한 신청에서만 1명을 입장시킨다', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    usePhoneSize(tester, width: 320, height: 568);
    await tester.pumpAndSettle();
    await _search(tester);
    final rows = tester
        .widgetList<QrDetailRow>(find.byType(QrDetailRow))
        .toList();
    expect(rows.map((row) => row.name), ['한별', '한별']);
    expect(rows.first.phone, contains('0310'));
    expect(rows.last.phone, contains('0420'));
    await capture(tester, 'entry-management');

    await _select(tester, 31);
    expect(
      find.descendant(
        of: _key('selected'),
        matching: find.textContaining('0310'),
      ),
      findsOneWidget,
    );
    await _tap(tester, _key('cancel'));
    expect(repository.admissions, isEmpty);

    await _select(tester, 42);
    expect(
      find.descendant(
        of: _key('selected'),
        matching: find.textContaining('0420'),
      ),
      findsOneWidget,
    );
    expect(repository.admissions, isEmpty);
    await _tap(tester, _key('confirm'));
    expect(repository.admissions, [(17, 42)]);
    expect(repository.searches, ['한별', '한별']);
    expect(repository.statusReads, [17, 17]);
    expect(find.byType(AppBottomSheet), findsOneWidget);
    expect(tester.getTopLeft(_key('receipt')).dy, greaterThanOrEqualTo(0));
    expect(
      find.descendant(
        of: _key('receipt'),
        matching: find.textContaining('0420'),
      ),
      findsOneWidget,
    );
    expect(
      _receiptRows(tester),
      containsAll([
        (label: '신청 매수', value: '2매'),
        (label: '남은 인원', value: '0명'),
        (label: '초대 밴드', value: '선택 안 함'),
        (label: '신청 상태', value: '입금 확인'),
      ]),
    );
  });

  testWidgets('같은 QR을 연달아 감지해도 한 번 입장시키고 서버의 관객 정보와 남은 인원을 보여 준다', (
    tester,
  ) async {
    final repository = _Repository();
    const info = ShowMetaText(['테스트 공연', '오늘 19:30']);
    await _open(tester, repository, concertInfo: info);
    expect(find.byWidget(info), findsOneWidget);
    await capture(tester, 'live-entry-scan');
    const token = '0123456789abcdef0123456789abcdef';
    final scanner = tester.widget<LiveEntryScanner>(
      find.byType(LiveEntryScanner),
    );
    scanner.onScan(token);
    scanner.onScan(token);
    await tester.pumpAndSettle();

    expect(repository.scans, [token]);
    expect(repository.admissions, isEmpty);
    expect(
      find.descendant(of: _key('receipt'), matching: find.textContaining('여름')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _key('receipt'),
        matching: find.textContaining('0123'),
      ),
      findsOneWidget,
    );
    expect(find.byType(LiveEntryScanner), findsNothing);
    expect(
      _receiptRows(tester),
      containsAll([
        (label: '신청 매수', value: '3매'),
        (label: '남은 인원', value: '2명'),
        (label: '초대 밴드', value: '한밤밴드'),
        (label: '신청 상태', value: '입장 처리됨'),
        (label: '입장 시각', value: '19:45'),
      ]),
    );
    expect(find.textContaining(token), findsNothing);
    expect(find.byWidget(info), findsOneWidget);
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      AppColors.concertDark.backgroundNormal,
    );
    final badge = tester.widget<AppTag>(find.byType(AppTag));
    expect(badge.backgroundColor, AppColors.concertDark.primaryTintSurface);
    expect(badge.foregroundColor, AppColors.concertDark.accentText);
    await capture(tester, 'live-entry-receipt');

    repository.denyStatus = true;
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(_key('receipt'), findsNothing);
    expect(find.textContaining('여름'), findsNothing);
    expect(find.textContaining('0123'), findsNothing);
  });

  testWidgets('현장 금액이 없으면 직접 확인을 안내하고 확인 뒤 한 명만 입장시킨다', (tester) async {
    final repository = _Repository()
      ..onsite = true
      ..onsiteAmount = null;
    await _open(tester, repository);
    await _search(tester);
    await _select(tester, 31);

    expect(find.textContaining('신청 전체 입금액'), findsNothing);
    expect(find.textContaining('직접 확인'), findsOneWidget);
    expect(find.textContaining('첫 1명'), findsOneWidget);
    expect(tester.widget<AppButton>(_key('confirm')).onPressed, isNull);
    await _tap(tester, find.byType(AppCheckbox));
    expect(repository.admissions, isEmpty);
    await _tap(tester, _key('confirm'));

    expect(repository.admissions, [(17, 31)]);
    expect(_receiptRows(tester), contains((label: '남은 인원', value: '1명')));
    expect(find.textContaining('직접 확인'), findsNothing);
  });

  testWidgets('현장 2매는 신청별로 전액을 확인해야 하고 연타해도 1명만 입장한다', (tester) async {
    final repository = _Repository()..onsite = true;
    await _open(tester, repository);
    await _search(tester);
    await _select(tester, 31);
    final check = find.byType(AppCheckbox);
    final confirm = _key('confirm');
    expect(
      tester
          .widget<QrListCard>(find.byType(QrListCard))
          .rows
          .map((r) => r.value),
      contains('24000원'),
    );
    expect(find.textContaining('직접 확인'), findsNothing);
    expect(_key('onsite_payment'), findsOneWidget);
    expect(tester.widget<AppButton>(confirm).onPressed, isNull);
    await _tap(tester, confirm);
    expect(repository.admissions, isEmpty);
    await _tap(tester, check);
    expect(tester.widget<AppButton>(confirm).onPressed, isNotNull);
    await _tap(tester, _key('cancel'));
    expect(repository.admissions, isEmpty);
    await _select(tester, 42);
    expect(tester.widget<AppCheckbox>(check).checked, isFalse);
    expect(tester.widget<AppButton>(confirm).onPressed, isNull);
    await _tap(tester, _key('cancel'));
    await _select(tester, 31);
    expect(tester.widget<AppCheckbox>(check).checked, isFalse);
    await _tap(tester, check);
    expect(repository.admissions, isEmpty);
    await capture(tester, 'live-entry-onsite-checked');
    await tester.ensureVisible(confirm);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(repository.admissions, [(17, 31)]);
    expect(_key('receipt'), findsOneWidget);
    expect(_receiptRows(tester).map((row) => row.value), contains('1명'));
    await _tap(tester, _key('done'));
    await _select(tester, 31);
    expect(check, findsNothing);
    expect(tester.widget<AppButton>(confirm).onPressed, isNotNull);
  });

  testWidgets('현장 입장 거절은 닫을 때까지 유지하고 다시 선택하면 전액 확인을 초기화한다', (tester) async {
    final repository = _Repository()
      ..onsite = true
      ..bookingFailure = 'ENTRY_003';
    await _open(tester, repository);
    await _search(tester);
    await _select(tester, 31);
    await _tap(tester, find.byType(AppCheckbox));
    await _tap(tester, _key('confirm'));
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(_key('receipt'), findsNothing);
    expect(_key('retry'), findsOneWidget);
    await _tap(tester, _key('retry'));
    await _select(tester, 31);
    expect(tester.widget<AppButton>(_key('confirm')).onPressed, isNull);
    expect(repository.admissions, [(17, 31)]);
  });

  testWidgets('응답을 놓치면 입장을 막고 쓰기 재시도 없이 최신 현황과 같은 명단을 재조회한다', (tester) async {
    final repository = _Repository()..loseReceipt = true;
    await _open(tester, repository);
    await _search(tester);
    await _select(tester, 42);
    await _tap(tester, _key('confirm'));
    expect(repository.admissions, [(17, 42)]);
    expect(find.byType(LiveEntryScanner), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_key('reconcile'), findsOneWidget);
    expect(tester.widget<QrDetailRow>(_key('guest_42')).onTap, isNull);

    await _tap(tester, _key('reconcile'));
    expect(repository.admissions, [(17, 42)]);
    expect(repository.searches, ['한별', '한별']);
    expect(repository.statusReads, [17, 17]);
    expect(_key('reconcile'), findsNothing);
    expect(tester.widget<QrDetailRow>(_key('guest_42')).onTap, isNotNull);
  });

  testWidgets('스캐너에서 입장 현황을 보고 카메라를 닫아 끝 네 자리로 검색한다', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    expect(find.bySemanticsLabel('입금 확인 4명 중 0명 입장'), findsOneWidget);
    final staleScanner = tester.widget<LiveEntryScanner>(
      find.byType(LiveEntryScanner),
    );
    await _tap(tester, _key('scanner_search'));
    expect(find.byType(LiveEntryScanner), findsNothing);
    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(field.focusNode.hasFocus, isTrue);
    staleScanner.onScan('0123456789abcdef0123456789abcdef');
    await tester.enterText(find.byType(TextField), '0310');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(repository.searches, ['0310']);
    expect(repository.scans, isEmpty);
    expect(repository.admissions, isEmpty);
  });

  testWidgets('스캐너 닫기는 이전 화면으로 바로 나가고 입장을 만들지 않는다', (tester) async {
    final repository = _Repository();
    var closed = 0;
    await _open(tester, repository, onClose: () => closed++);
    await _tap(tester, find.byTooltip('닫기'));
    expect(closed, 1);
    expect(repository.scans, isEmpty);
  });

  for (final fromHome in [true, false]) {
    final origin = fromHome ? '홈에서 연' : '주소로 직접 연';
    testWidgets('$origin 검색에서 뒤로 가면 스캐너로, 한 번 더 누르면 이전 화면으로 이동한다', (
      tester,
    ) async {
      final repository = _Repository();
      final concert = FakeConcertRepository.sample.copyWith(
        concertId: 17,
        performDate: '2026-12-10',
        startTime: '19:30:00',
      );
      final entryPath = AppRoutes.showEntryOf('17');
      final showPath = AppRoutes.showOf('17');
      final router = GoRouter(
        initialLocation: fromHome ? AppRoutes.home : entryPath,
        routes: [
          GoRoute(path: AppRoutes.home, builder: (_, _) => const Scaffold()),
          GoRoute(path: AppRoutes.show, builder: (_, _) => const Scaffold()),
          concertEntryRoute(),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            liveEntryRepositoryProvider.overrideWithValue(repository),
            concertRepositoryProvider.overrideWithValue(
              FakeConcertRepository(concerts: [concert]),
            ),
            myConcertsClockProvider.overrideWithValue(
              () => DateTime.utc(2026, 12, 9, 16),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (fromHome) {
        unawaited(router.push<void>(entryPath));
        await tester.pumpAndSettle();
      }
      expect(find.byType(LiveEntryScanner), findsOneWidget);
      expect(
        find.textContaining(concert.title, findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('오늘 19:30', findRichText: true),
        findsOneWidget,
      );
      await _tap(tester, _key('scanner_search'));
      expect(find.byType(LiveEntryScanner), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(LiveEntryScanner), findsOneWidget);
      expect(repository.scans, isEmpty);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        router.state.matchedLocation,
        fromHome ? AppRoutes.home : showPath,
      );
    });
  }

  testWidgets('홈에서 스캔을 눌러도 서버가 거절하면 카메라를 열지 않고 재조회 성공 뒤 스캐너를 연다', (
    tester,
  ) async {
    final repository = _Repository()..denyStatus = true;
    await _open(tester, repository);
    expect(find.byType(LiveEntryScanner), findsNothing);
    repository.denyStatus = false;
    await _tap(tester, _key('refresh'));
    expect(find.byType(LiveEntryScanner), findsOneWidget);
    expect(repository.scans, isEmpty);
  });

  testWidgets('QR 응답 유실 뒤 현황만 다시 읽어서는 카메라가 다시 열리지 않는다', (tester) async {
    final repository = _Repository()..loseReceipt = true;
    await _open(tester, repository);
    final scanner = tester.widget<LiveEntryScanner>(
      find.byType(LiveEntryScanner),
    );
    scanner.onScan('0123456789abcdef0123456789abcdef');
    await tester.pumpAndSettle();
    await _tap(tester, _key('reconcile'));
    expect(repository.statusReads, [17, 17]);
    expect(find.byType(LiveEntryScanner), findsNothing);
    expect(repository.scans, hasLength(1));
    await _tap(tester, _key('restart'));
    expect(find.byType(LiveEntryScanner), findsOneWidget);
    expect(repository.scans, hasLength(1));
  });

  testWidgets('수동 입장 성공 후 현황 조회만 실패해도 같은 이름을 다시 찾을 수 있다', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    await _search(tester);
    await _select(tester, 31);
    repository.failNextStatus = true;
    await _tap(tester, _key('confirm'));
    await _tap(tester, _key('refresh'));
    await _tap(tester, _key('done'));
    await _search(tester);
    expect(repository.searches, ['한별', '한별']);
    expect(_key('guest_42'), findsOneWidget);
    expect(repository.admissions, [(17, 31)]);
  });

  testWidgets('다른 공연 응답은 재스캔할 때까지 카메라를 멈추고 자동 재전송하지 않는다', (tester) async {
    final repository = _Repository()..scanFailure = 'ENTRY_002';
    await _open(tester, repository);
    final scanner = tester.widget<LiveEntryScanner>(
      find.byType(LiveEntryScanner),
    );
    scanner.onScan('0123456789abcdef0123456789abcdef');
    await tester.pumpAndSettle();
    expect(find.byType(LiveEntryScanner), findsNothing);
    expect(_key('retry'), findsOneWidget);
    await capture(tester, 'entry-error');
    await _tap(tester, _key('retry'));
    expect(find.byType(LiveEntryScanner), findsOneWidget);
    scanner.onScan('123456789abcdef0123456789abcdef0');
    expect(repository.scans, hasLength(1));
  });

  testWidgets('사용한 QR을 거절하면 입장 영수증과 잔여 배지를 표시하지 않는다', (tester) async {
    final repository = _Repository()..scanFailure = 'ENTRY_004';
    await _open(tester, repository);
    final scanner = tester.widget<LiveEntryScanner>(
      find.byType(LiveEntryScanner),
    );
    scanner.onScan('0123456789abcdef0123456789abcdef');
    await tester.pumpAndSettle();
    expect(_key('retry'), findsOneWidget);
    expect(_key('receipt'), findsNothing);
    expect(find.byType(AppTag), findsNothing);
    expect(find.byType(LiveEntryScanner), findsNothing);
    expect(repository.scans, hasLength(1));
    await capture(tester, 'live-entry-reused');
  });

  testWidgets('다음 스캔 전까지 카메라가 열리지 않고 뒤늦은 이전 감지를 버린다', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    final scanner = tester.widget<LiveEntryScanner>(
      find.byType(LiveEntryScanner),
    );
    // 조준 틀은 정사각형에 가까운 유일한 AspectRatio다.
    final frame = find.byType(AspectRatio);
    final aimed = tester.getRect(frame);
    scanner.onScan('0123456789abcdef0123456789abcdef');
    await tester.pumpAndSettle();
    expect(find.byType(LiveEntryScanner), findsNothing);
    await _tap(tester, _key('done'));
    final next = tester.widget<LiveEntryScanner>(find.byType(LiveEntryScanner));
    expect(_key('receipt'), findsNothing);
    final check = find.byWidgetPredicate(
      (widget) => widget is AppIcon && widget.icon == AppIcons.entryCheckCircle,
    );
    final count = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.liveRegion == true &&
          widget.properties.label != null,
    );
    expect(check, findsOneWidget);
    expect(count, findsOneWidget);
    expect(
      tester.getBottomLeft(check).dy,
      lessThan(tester.getTopLeft(count).dy),
    );
    await capture(tester, 'live-entry-count-with-notice');
    // 알림이 뜨고 사라져도 다음 QR을 맞추는 틀은 그대로다.
    expect(tester.getRect(frame), aimed);
    await tester.pump(const Duration(seconds: 3));
    expect(check, findsNothing);
    expect(tester.getRect(frame), aimed);
    scanner.onScan('123456789abcdef0123456789abcdef0');
    expect(repository.scans, hasLength(1));
    next.onScan('123456789abcdef0123456789abcdef0');
    await tester.pumpAndSettle();
    expect(repository.scans, hasLength(2));
    expect(_key('receipt'), findsOneWidget);
  });

  testWidgets('검색은 마지막 입력만 조회하고 입력을 지우거나 결과가 없으면 이전 신청을 감춘다', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    await _tap(tester, _key('scanner_search'));
    await capture(tester, 'entry-search-empty');
    await tester.enterText(find.byType(TextField), '한');
    await tester.pump();
    await tester.enterText(find.byType(TextField), '한별');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(repository.searches, ['한별']);
    await capture(tester, 'entry-search-results');
    final stale = tester.widget<QrDetailRow>(_key('guest_31')).onTap!;
    await tester.enterText(find.byType(TextField), '0000');
    await tester.pump();
    stale();
    expect(_key('selected'), findsNothing);
    expect(find.byType(QrDetailRow), findsNothing);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(repository.searches, ['한별', '0000']);
    expect(find.byType(QrDetailRow), findsNothing);
    await capture(tester, 'entry-no-match');
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(repository.searches, hasLength(2));
  });
}
