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
import 'package:highfive/shared/widgets/app_dialog.dart';

class _Repository implements BookingManagementRepository {
  final reads = <({LiveBookingStatus? status, String keyword})>[];
  final confirmed = <List<int>>[];
  final reverted = <int>[];
  final canceled = <int>[];
  bool canManage = true;
  bool canView = true;
  bool fail = false;
  String firstApplicant = '관객1';
  String firstDepositor = '입금자1';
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
          name: id == 1 ? firstApplicant : '관객$id',
          phoneLast4: '1234',
          status: switch (id) {
            3 => LiveBookingStatus.paid,
            4 => LiveBookingStatus.canceled,
            _ => LiveBookingStatus.paymentPending,
          },
          quantity: 1,
          depositorName: id == 1 ? firstDepositor : '입금자$id',
          invitedBandId: switch (id) {
            1 || 3 => 11,
            2 => 12,
            _ => null,
          },
          invitedBandName: id == 4 ? null : '동명 밴드',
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

// 읽기 전용 계정이나 선택이 없는 경우에는 실행할 수 있는 버튼이 없어야 한다.
void _expectNoAction(WidgetTester tester, String id) {
  final buttons = tester.widgetList<AppButton>(_control(id));
  expect(buttons.where((button) => button.onPressed != null), isEmpty);
}

Finder _dialogButtons() => find.descendant(
  of: find.byType(AppDialog),
  matching: find.byType(AppButton),
);

// 확인 창의 버튼은 닫기, 처리 순서다.
Future<void> _confirmDialog(WidgetTester tester) async {
  await tester.tap(_dialogButtons().last);
  await tester.pumpAndSettle();
}

Future<void> _closeDialog(WidgetTester tester) async {
  await tester.tap(_dialogButtons().first);
  await tester.pumpAndSettle();
}

Finder _inDialog(String value) => find.descendant(
  of: find.byType(AppDialog),
  matching: find.textContaining(value),
);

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
    await _tap(tester, 'select_1');
    await _tap(tester, 'more_1');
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
    expect(repository.reads, [(status: null, keyword: '')]);
    expect(_control('row_1'), findsNothing);
    expect(_control('row_2'), findsOneWidget);
    _expectNoAction(tester, 'confirm');
    await _tap(tester, 'select_2');
    await _tap(tester, 'filter_paid');
    expect(repository.reads, [(status: null, keyword: '')]);
    expect(_control('row_2'), findsNothing);
    expect(repository.confirmed, isEmpty);
  });

  testWidgets('신청자명과 초대 팀·상태 조건을 조합하고 보이는 신청만 입금 확인한다', (tester) async {
    final repository = await _mount(tester);
    final search = find.descendant(
      of: _control('search'),
      matching: find.byType(EditableText),
    );
    await tester.enterText(search, ' 관객2 ');
    await tester.pumpAndSettle();
    expect(_control('row_2'), findsOneWidget);
    expect(_control('row_1'), findsNothing);
    await _tap(tester, 'select_2');
    await _tap(tester, 'band_picker');
    await _tap(tester, 'band_11');
    expect(_control('row_2'), findsNothing);
    expect(_control('confirm'), findsNothing);
    await _tap(tester, 'band_picker');
    expect(_control('band_12'), findsOneWidget);
    expect(_control('band_none'), findsOneWidget);
    for (final id in [11, 12]) {
      expect(
        find.descendant(
          of: _control('band_$id'),
          matching: find.text('동명 밴드 (#$id)'),
        ),
        findsOneWidget,
      );
    }
    await _tap(tester, 'band_12');
    expect(_control('row_2'), findsOneWidget);
    _expectNoAction(tester, 'confirm');
    await tester.ensureVisible(search);
    await tester.enterText(search, '');
    await tester.pumpAndSettle();
    await _tap(tester, 'filter_paymentPending');
    await _tap(tester, 'band_picker');
    await _tap(tester, 'band_11');
    expect(_control('row_1'), findsOneWidget);
    expect(_control('row_2'), findsNothing);
    expect(_control('row_3'), findsNothing);
    await _tap(tester, 'select_all');
    await _tap(tester, 'confirm');
    await _confirmDialog(tester);
    expect(repository.confirmed, [
      [1],
    ]);
    await _tap(tester, 'filter_all');
    await _tap(tester, 'band_picker');
    await _tap(tester, 'band_none');
    expect(_control('row_4'), findsOneWidget);
    expect(_control('row_1'), findsNothing);
    await _tap(tester, 'band_picker');
    await _tap(tester, 'band_all');
    expect(_control('row_1'), findsOneWidget);
    expect(_control('row_2'), findsOneWidget);
    expect(repository.reads.length, 2);
  });

  testWidgets('선택된 입금과 상태 변경은 각각 최종 확인 후 실행된다', (tester) async {
    final repository = await _mount(tester);
    await _tap(tester, 'select_1');
    await _tap(tester, 'confirm');
    expect(repository.confirmed, isEmpty);
    await _confirmDialog(tester);
    expect(repository.confirmed.single, [1]);
    await _tap(tester, 'select_1');
    await _tap(tester, 'select_2');
    await _tap(tester, 'confirm');
    expect(_inDialog('30,000원 (2매)'), findsOneWidget);
    await _confirmDialog(tester);
    expect(repository.confirmed.last, [1, 2]);
    await _tap(tester, 'revert_3');
    expect(repository.reverted, isEmpty);
    await _confirmDialog(tester);
    expect(repository.reverted, [3]);
    await _tap(tester, 'cancel_4');
    expect(_inDialog('입금자4'), findsOneWidget);
    expect(_inDialog('15,000원 (1매)'), findsOneWidget);
    await _closeDialog(tester);
    expect(repository.canceled, isEmpty);
    await _tap(tester, 'cancel_4');
    await _confirmDialog(tester);
    expect(repository.canceled, [4]);
  });

  testWidgets('한 건 입금 확인은 다른 행의 체크와 독립적이고 최종 확인 후 전송한다', (tester) async {
    final repository = await _mount(tester);
    await _tap(tester, 'select_2');
    await _tap(tester, 'confirmOne_1');
    expect(repository.confirmed, isEmpty);
    expect(_inDialog(repository.firstDepositor), findsOneWidget);
    expect(_inDialog('입금자2'), findsNothing);
    await _confirmDialog(tester);
    expect(repository.confirmed, [
      [1],
    ]);
  });

  testWidgets('앱 복귀 시 늦은 연락처 응답과 회수된 역할을 재사용하지 않는다', (tester) async {
    final repository = await _mount(tester);
    repository.delayedPhone = Completer();
    await _tap(tester, 'more_1');
    await _tap(tester, 'phone_1');
    expect(repository.phoneReads, 1);
    repository.canManage = false;
    repository.canView = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    repository.delayedPhone!.complete('01000001234');
    await tester.pumpAndSettle();
    expect(find.text('01000001234'), findsNothing);
    expect(_control('more_1'), findsNothing);
    expect(_control('phone_1'), findsNothing);
    expect(repository.phoneReads, 1);
    expect(_control('select_all'), findsNothing);
    _expectNoAction(tester, 'confirm');
    _expectNoAction(tester, 'revert_3');
    _expectNoAction(tester, 'cancel_4');
    expect(repository.confirmed, isEmpty);
    expect(repository.reverted, isEmpty);
    expect(repository.canceled, isEmpty);
  });

  testWidgets('다른 화면을 다녀오면 연락처와 선택을 폐기한다', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await _mount(tester, navigator: navigator);
    await _tap(tester, 'select_1');
    await _tap(tester, 'more_1');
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
    _expectNoAction(tester, 'confirm');
  });

  testWidgets('320 폭에서 글자를 확대해도 긴 신청자와 입금자·금액·매수를 명단에서 구분한다', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final source = _Repository()
      ..firstApplicant = '긴 이름을 사용한 관객 대표 신청자'
      ..firstDepositor = '동명이인 구분을 위한 예금주 이름';
    await _mount(tester, source: source);
    final row = _control('row_1');
    for (final value in [
      source.firstApplicant,
      source.firstDepositor,
      '15,000원',
      '1매',
    ]) {
      expect(
        find.descendant(
          of: row,
          matching: find.textContaining(value, findRichText: true),
        ),
        findsWidgets,
        reason: value,
      );
    }
    expect(_control('phone_1'), findsNothing);
    await _tap(tester, 'more_1');
    expect(_control('phone_1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('상세를 닫으면 이미 본 번호와 늦은 전화번호 응답을 폐기한다', (tester) async {
    final repository = await _mount(tester);
    await _tap(tester, 'more_1');
    expect(repository.phoneReads, 0);
    await _tap(tester, 'phone_1');
    expect(_control('number_1'), findsOneWidget);
    await _tap(tester, 'more_1');
    expect(find.text('01000001234'), findsNothing);
    await _tap(tester, 'more_1');
    expect(_control('number_1'), findsNothing);
    final delayed = repository.delayedPhone = Completer<String>();
    await _tap(tester, 'phone_1');
    expect(repository.phoneReads, 2);
    await _tap(tester, 'more_1');
    delayed.complete('01000001234');
    await tester.pumpAndSettle();
    await _tap(tester, 'more_1');
    expect(_control('number_1'), findsNothing);
    expect(find.text('01000001234'), findsNothing);
    expect(repository.phoneReads, 2);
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
