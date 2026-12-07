import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/booking_management_repository.dart';
import 'package:highfive/features/ticketing/models/live_booking.dart';
import 'package:highfive/features/ticketing/presentation/providers/booking_management_providers.dart';
import 'package:highfive/features/ticketing/presentation/views/live_booking_management.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';

class _Repository implements BookingManagementRepository {
  final reads = <({LiveBookingStatus? status, String keyword})>[];
  final confirmed = <List<int>>[];
  final reverted = <int>[];
  final canceled = <int>[];
  bool canManage = true;
  bool canView = true;
  bool fail = false;
  int phoneReads = 0;
  Completer<String>? delayedPhone;

  @override
  Future<LiveBookingList> list(
    int concertId, {
    LiveBookingStatus? status,
    String keyword = '',
  }) async {
    reads.add((status: status, keyword: keyword));
    if (fail) throw StateError('서버 오류');
    final rows = [
      for (final id in [1, 2, 3, 4])
        LiveBooking(
          bookingId: id,
          name: '관객$id',
          phoneLast4: '1234',
          status: switch (id) {
            3 => LiveBookingStatus.paid,
            4 => LiveBookingStatus.canceled,
            _ => LiveBookingStatus.paymentPending,
          },
          quantity: 1,
          depositorName: '입금자$id',
          amount: 15000,
          payType: LiveBookingPayType.online,
          cancelState: id == 4 ? LiveBookingCancelState.refundNeeded : null,
          appliedAt: DateTime.utc(2026, 12, 1),
        ),
    ];
    return LiveBookingList(
      canManagePayment: canManage,
      canViewPhone: canView,
      counts: {
        for (final filter in LiveBookingStatus.values)
          filter: rows.where((row) => row.status == filter).length,
      },
      bookings: rows
          .where(
            (row) =>
                (status == null || row.status == status) &&
                row.depositorName.contains(keyword),
          )
          .toList(),
    );
  }

  @override
  Future<LiveBookingSummary> summary(int concertId) async {
    const amount = LiveBookingAmount(
      amount: 15000,
      canceledAmount: 0,
      canceledQuantity: 0,
    );
    const none = LiveBookingAmount(
      amount: 0,
      canceledAmount: 0,
      canceledQuantity: 0,
    );
    return const LiveBookingSummary(
      total: amount,
      bands: [LiveBandAmount(bandId: 6, bandName: '초대팀', amount: amount)],
      none: none,
    );
  }

  @override
  Future<String> phone(int concertId, int bookingId) {
    phoneReads++;
    return delayedPhone?.future ?? Future.value('01000001234');
  }

  @override
  Future<void> confirm(int concertId, List<int> bookingIds) async =>
      confirmed.add(bookingIds);
  @override
  Future<void> revertPayment(int concertId, int bookingId) async =>
      reverted.add(bookingId);
  @override
  Future<void> completeCancellation(int concertId, int bookingId) async =>
      canceled.add(bookingId);
}

Finder _control(String id) => find.byKey(ValueKey('live_booking_$id'));

Future<void> _tap(WidgetTester tester, String id) async {
  final target = _control(id);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<_Repository> _mount(
  WidgetTester tester, {
  _Repository? source,
  GlobalKey<NavigatorState>? navigator,
}) async {
  final repository = source ?? _Repository();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 680);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bookingManagementRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        navigatorKey: navigator,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: LiveBookingManagement(concertId: 8),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

void main() {
  testWidgets('검색이나 필터를 바꾸면 이전 입금 선택과 전체 연락처가 사라진다', (tester) async {
    final repository = await _mount(tester);
    expect(_control('summary'), findsOneWidget);
    await _tap(tester, 'select_1');
    await _tap(tester, 'phone_1');
    expect(_control('number_1'), findsOneWidget);
    await tester.ensureVisible(_control('search'));
    await tester.enterText(
      find.descendant(
        of: _control('search'),
        matching: find.byType(EditableText),
      ),
      '입금자2',
    );
    await tester.pumpAndSettle();
    expect(_control('number_1'), findsNothing);
    await _tap(tester, 'search_submit');
    expect(repository.reads.last.keyword, '입금자2');
    expect(_control('row_1'), findsNothing);
    expect(_control('row_2'), findsOneWidget);
    expect(tester.widget<AppButton>(_control('confirm')).onPressed, isNull);
    await _tap(tester, 'select_2');
    await _tap(tester, 'filter_paid');
    expect(repository.reads.last, (
      status: LiveBookingStatus.paid,
      keyword: '입금자2',
    ));
    expect(_control('row_2'), findsNothing);
    expect(repository.confirmed, isEmpty);
  });

  testWidgets('선택된 입금과 상태 변경은 각각 최종 확인 후 실행된다', (tester) async {
    final repository = await _mount(tester);
    await _tap(tester, 'select_1');
    await _tap(tester, 'confirm');
    expect(repository.confirmed, isEmpty);
    await _tap(tester, 'apply');
    expect(repository.confirmed.single, [1]);
    await _tap(tester, 'select_1');
    await _tap(tester, 'select_2');
    await _tap(tester, 'confirm');
    await _tap(tester, 'apply');
    expect(repository.confirmed.last, [1, 2]);
    await _tap(tester, 'revert_3');
    expect(repository.reverted, isEmpty);
    await _tap(tester, 'apply');
    expect(repository.reverted, [3]);
    await _tap(tester, 'cancel_4');
    expect(repository.canceled, isEmpty);
    await _tap(tester, 'apply');
    expect(repository.canceled, [4]);
  });

  testWidgets('앱 복귀 시 늦은 연락처 응답과 회수된 역할을 재사용하지 않는다', (tester) async {
    final repository = await _mount(tester);
    repository.delayedPhone = Completer();
    await _tap(tester, 'phone_1');
    expect(repository.phoneReads, 1);
    repository.canManage = false;
    repository.canView = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    repository.delayedPhone!.complete('01000001234');
    await tester.pumpAndSettle();
    expect(find.text('01000001234'), findsNothing);
    expect(_control('phone_1'), findsNothing);
    expect(tester.widget<AppButton>(_control('confirm')).onPressed, isNull);
    expect(tester.widget<AppButton>(_control('revert_3')).onPressed, isNull);
    expect(tester.widget<AppButton>(_control('cancel_4')).onPressed, isNull);
  });

  testWidgets('다른 화면을 다녀오면 연락처와 선택을 폐기한다', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await _mount(tester, navigator: navigator);
    await _tap(tester, 'select_1');
    await _tap(tester, 'phone_1');
    expect(_control('number_1'), findsOneWidget);
    unawaited(
      navigator.currentState!.push<void>(
        MaterialPageRoute(builder: (_) => const Scaffold()),
      ),
    );
    await tester.pumpAndSettle();
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(_control('number_1'), findsNothing);
    expect(tester.widget<AppButton>(_control('confirm')).onPressed, isNull);
  });

  testWidgets('조회 실패 시 화면에서 재시도해 명단을 복구한다', (tester) async {
    final repository = _Repository()..fail = true;
    await _mount(tester, source: repository);
    expect(_control('row_1'), findsNothing);
    repository.fail = false;
    await _tap(tester, 'retry');
    expect(_control('row_1'), findsOneWidget);
  });
}
