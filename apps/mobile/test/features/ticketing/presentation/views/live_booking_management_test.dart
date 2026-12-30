import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/ticketing/data/repositories/booking_management_repository.dart';
import 'package:highfive/features/ticketing/models/live_booking.dart';
import 'package:highfive/features/ticketing/presentation/providers/booking_management_providers.dart';
import 'package:highfive/features/ticketing/presentation/views/live_booking_management.dart';
import 'package:highfive/features/ticketing/presentation/view_models/live_booking_view_model.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_chip.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/app_selection_controls.dart';
import 'package:highfive/shared/widgets/app_tag.dart';
import 'package:mixpanel_flutter_session_replay/mixpanel_flutter_session_replay.dart';

class _Repository implements BookingManagementRepository {
  final reads = <({LiveBookingStatus? status, String keyword})>[];
  final confirmed = <List<int>>[];
  final reverted = <int>[];
  final revertErrors = <int, ApiException>{};
  final canceled = <int>[];
  final extra = <LiveBooking>[];
  bool canManage = true;
  bool canView = true;
  bool fail = false;
  String firstApplicant = '관객1';
  String firstDepositor = '입금자1';
  int phoneReads = 0;
  Completer<String>? delayedPhone;
  Completer<void>? pendingList;
  Completer<void>? pendingWrite;

  @override
  Future<LiveBookingList> list(
    int concertId, {
    LiveBookingStatus? status,
    String keyword = '',
  }) async {
    reads.add((status: status, keyword: keyword));
    if (pendingList case final request?) await request.future;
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
      ...extra,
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
  Future<void> confirm(int concertId, List<int> bookingIds) async {
    confirmed.add(bookingIds);
    if (pendingWrite case final request?) await request.future;
  }

  @override
  Future<void> revertPayment(int concertId, int bookingId) async {
    reverted.add(bookingId);
    if (revertErrors[bookingId] case final error?) throw error;
  }

  @override
  Future<void> completeCancellation(int concertId, int bookingId) async =>
      canceled.add(bookingId);
}

LiveBooking _extra(
  int id,
  LiveBookingStatus status, {
  LiveBookingPayType payType = LiveBookingPayType.online,
  LiveBookingCancelState? cancellation,
  int amount = 30000,
}) => LiveBooking(
  bookingId: id,
  name: '관객$id',
  phoneLast4: '0000',
  status: status,
  quantity: 2,
  depositorName: '입금자$id',
  amount: amount,
  payType: payType,
  cancelState: cancellation,
  appliedAt: DateTime.utc(2026, 12, 1),
);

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
  Widget? header,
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
        home: Scaffold(
          body: SingleChildScrollView(
            child: LiveBookingManagement(
              concertId: 8,
              headerBuilder: header == null ? null : (_) => header,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

void main() {
  testWidgets('새로고침 중 명단과 검색 커서·필터 위치를 유지하고 권한을 다시 적용한다', (tester) async {
    final repository = await _mount(tester);
    await _tap(tester, 'filter_online');
    final input = find.byType(EditableText);
    await tester.enterText(input, ' 관객 ');
    await tester.pumpAndSettle();
    final edit = tester.widget<EditableText>(input);
    final query = edit.controller;
    final focus = edit.focusNode;
    query.selection = const TextSelection.collapsed(offset: 2);
    final refresh = _control('refresh');
    await tester.ensureVisible(refresh);
    await tester.pumpAndSettle();
    final before = tester.getRect(refresh);
    final first = tester.getRect(_control('row_1'));
    final row = tester.element(_control('row_1'));
    final current = repository.pendingList = Completer();
    await tester.tap(refresh);
    await tester.pump();
    expect(_control('row_1'), findsOneWidget);
    expect(tester.getRect(_control('row_1')), first);
    expect(tester.element(_control('row_1')), same(row));
    expect(tester.getRect(refresh), before);
    expect(tester.widget<AppButton>(refresh).loading, isTrue);
    expect(tester.widget<EditableText>(input).controller, same(query));
    expect(focus.hasFocus, isTrue);
    await tester.tap(refresh);
    await tester.pump();
    expect(repository.reads, hasLength(2));
    repository.canManage = false;
    repository.canView = false;
    current.complete();
    await tester.pumpAndSettle();
    expect(tester.getRect(refresh), before);
    expect(tester.widget<EditableText>(input).focusNode, same(focus));
    expect(tester.element(_control('row_1')), same(row));
    expect(focus.hasFocus, isTrue);
    expect(query.text, ' 관객 ');
    expect(query.selection.baseOffset, 2);
    expect(_control('row_3'), findsOneWidget);
    expect(_control('revert_3'), findsNothing);
    expect(_control('select_3'), findsNothing);
    expect(_control('row_4'), findsNothing);
    expect(_control('more_1'), findsNothing);
    expect(_control('confirmOne_1'), findsNothing);
    expect(find.textContaining(repository.firstDepositor), findsNothing);
  });

  testWidgets('갱신 중 전체 번호와 선택을 지우고 실패하면 이전 명단을 다시 표시하지 않는다', (tester) async {
    final repository = await _mount(tester);
    await _tap(tester, 'select_1');
    await _tap(tester, 'more_1');
    await _tap(tester, 'phone_1');
    expect(_control('number_1'), findsOneWidget);
    final current = repository.pendingList = Completer();
    final vm = ProviderScope.containerOf(tester.element(_control('row_1')))
        .read(liveBookingProvider(8).notifier);
    final pending = vm.reload();
    await tester.pump();
    expect(_control('number_1'), findsNothing);
    expect(_control('confirm'), findsNothing);
    expect(await vm.confirm({1}), isFalse);
    expect(await vm.revealPhone(1), isFalse);
    expect(repository.phoneReads, 1);
    expect(repository.confirmed, isEmpty);
    repository.fail = true;
    current.complete();
    await pending;
    await tester.pumpAndSettle();
    expect(_control('retry'), findsOneWidget);
    expect(_control('row_1'), findsNothing);
    expect(find.textContaining(repository.firstDepositor), findsNothing);
  });

  testWidgets('갱신 전에 연 확인 창에서 같은 신청 ID로 입금 처리를 실행하지 않는다', (tester) async {
    final repository = await _mount(tester);
    final element = tester.element(_control('row_1'));
    final vm = ProviderScope.containerOf(element)
        .read(liveBookingProvider(8).notifier);
    await _tap(tester, 'confirmOne_1');
    await vm.reload();
    await tester.pumpAndSettle();
    await _confirmDialog(tester);
    expect(tester.element(_control('row_1')), same(element));
    expect(repository.confirmed, isEmpty);
  });

  testWidgets('입금 반영 대기 중 행과 검색창이 사라지지 않고 중복 동작은 막는다', (tester) async {
    final repository = await _mount(tester);
    final pending = repository.pendingWrite = Completer();
    final read = repository.pendingList = Completer();
    final before = tester.element(_control('search'));
    final vm = ProviderScope.containerOf(before)
        .read(liveBookingProvider(8).notifier);
    final response = vm.confirm({1});
    await tester.pump();
    expect(_control('row_1'), findsOneWidget);
    expect(tester.element(_control('search')), same(before));
    expect(await vm.confirm({1}), isFalse);
    pending.complete();
    await tester.pump();
    expect(tester.element(_control('search')), same(before));
    expect(await vm.confirm({1}), isFalse);
    read.complete();
    expect(await response, isTrue);
    await tester.pumpAndSettle();
    expect(repository.confirmed, hasLength(1));
    expect(repository.reads, hasLength(2));
    expect(tester.element(_control('search')), same(before));
  });

  testWidgets('가로 필터 끝이 보이지 않아도 입금 처리와 재조회가 끝날 때까지 진행을 알린다', (tester) async {
    final repository = await _mount(tester);
    final write = repository.pendingWrite = Completer();
    final read = repository.pendingList = Completer();
    await _tap(tester, 'select_all');
    await _tap(tester, 'confirm');
    await tester.tap(_dialogButtons().last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(_control('refresh').hitTestable(), findsNothing);
    final status = find.text('입금 내역을 처리하고 있어요.');
    expect(status, findsOneWidget);
    final viewport = Offset.zero & tester.view.physicalSize;
    expect(viewport.contains(tester.getTopLeft(status)), isTrue);
    expect(viewport.contains(tester.getBottomRight(status)), isTrue);
    expect(_control('confirmOne_1').hitTestable(), findsNothing);
    _expectNoAction(tester, 'confirmOne_1');
    write.complete();
    await tester.pump();
    expect(status, findsOneWidget);
    read.complete();
    await tester.pumpAndSettle();
    expect(status, findsNothing);
    expect(repository.confirmed, [
      [1, 2],
    ]);
  });

  testWidgets('처리 중에 빈 필터로 옮겨도 응답이 올 때까지 진행을 알리고 돌아오면 버튼이 잠겨 있다', (
    tester,
  ) async {
    final repository = await _mount(tester);
    final write = repository.pendingWrite = Completer();
    await _tap(tester, 'confirmOne_1');
    await tester.tap(_dialogButtons().last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    final status = find.text('입금 내역을 처리하고 있어요.');
    Future<void> show(String filter) async {
      await tester.ensureVisible(_control(filter));
      await tester.pump();
      await tester.tap(_control(filter));
      await tester.pump();
      await tester.pump();
    }

    await show('filter_onsite');
    expect(_control('empty'), findsOneWidget);
    expect(status, findsOneWidget);
    await show('filter_online');
    expect(_control('confirmOne_1'), findsOneWidget);
    _expectNoAction(tester, 'confirmOne_1');
    expect(status, findsOneWidget);
    write.complete();
    await tester.pumpAndSettle();
    expect(status, findsNothing);
    expect(repository.confirmed, [
      [1],
    ]);
  });

  testWidgets('조회만 하는 계정의 취소 목록은 태그로 취소한 신청임을 알린다', (tester) async {
    await _mount(tester);
    await _tap(tester, 'filter_canceled');
    String label() => tester
        .widget<AppTag>(
          find.descendant(of: _control('row_4'), matching: find.byType(AppTag)),
        )
        .label;
    final managed = label();
    expect(_control('cancel_4'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await _mount(tester, source: _Repository()..canManage = false);
    await _tap(tester, 'filter_canceled');
    expect(_control('cancel_4'), findsNothing);
    expect(label(), isNot(managed));
    // 전체 목록과 같은 말을 쓴다.
    final canceled = label();
    await _tap(tester, 'filter_all');
    expect(label(), canceled);
  });

  testWidgets('작은 화면에서 명단을 검색하면 키보드 위에 검색어와 실행 버튼을 유지한다', (tester) async {
    await _mount(tester, header: const SizedBox(height: 176));
    tester.view
      ..physicalSize = const Size(320, 568)
      ..viewPadding = const FakeViewPadding(bottom: 34)
      ..padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    await tester.tap(_control('search'));
    await tester.pump();
    tester.view
      ..viewInsets = const FakeViewPadding(bottom: 300)
      ..padding = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(_control('search').hitTestable(), findsOneWidget);
    tester.testTextInput.enterText('입금자1');
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(_control('search')).dy,
      lessThanOrEqualTo(568 - 300),
    );
    expect(_control('search_submit').hitTestable(), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    await tester.tap(_control('search_submit'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('320 확대 명단에서 일괄 선택과 해제 때 첫 행 버튼을 가리거나 밀지 않는다', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _mount(tester, header: const SizedBox(height: 222));
    final row = _control('row_1');
    final single = _control('confirmOne_1');
    final first = tester.getTopLeft(row);
    final action = tester.getRect(single);
    await tester.tap(_control('select_all'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(row), first);
    expect(tester.getRect(single), action);
    final bulk = _control('confirm');
    expect(bulk.hitTestable(), findsOneWidget);
    expect(action.bottom, lessThanOrEqualTo(tester.getTopLeft(bulk).dy - 10));
    expect(single.hitTestable(at: const Alignment(0, .95)), findsOneWidget);
    await tester.tap(_control('select_all'));
    await tester.pumpAndSettle();
    expect(bulk, findsNothing);
    expect(tester.getTopLeft(row), first);
    expect(tester.getRect(single), action);
  });

  testWidgets('다중 선택 버튼은 명단을 밀지 않고 하단 안전 영역 위에 고정된다', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.resetPadding);
    await _mount(tester);
    tester.view.physicalSize = const Size(375, 480);
    await tester.pumpAndSettle();
    final first = tester.getTopLeft(_control('row_1'));
    await tester.tap(_control('select_all'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_control('row_1')), first);
    final before = tester.getRect(_control('confirm'));
    expect(before.bottom, lessThanOrEqualTo(480 - 34));
    expect(before.bottom, greaterThan(480 - 34 - 32));
    await tester.drag(_control('row_1'), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.getRect(_control('confirm')), before);
    expect(tester.getTopLeft(_control('row_1')).dy, lessThan(first.dy));
    expect(
      tester.getBottomLeft(_control('row_4')).dy,
      lessThanOrEqualTo(before.top),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 230);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(_control('confirm'), findsNothing);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await _tap(tester, 'confirm');
    expect(_control('confirm'), findsNothing);
    await _closeDialog(tester);
    expect(_control('confirm'), findsOneWidget);
  });

  testWidgets('일반 팀원은 입금자·전화번호·처리 버튼 없이 간단한 명단을 본다', (tester) async {
    final repository = await _mount(
      tester,
      source: _Repository()
        ..canManage = false
        ..canView = false,
    );
    expect(find.text(repository.firstApplicant), findsOneWidget);
    expect(
      find.textContaining(repository.firstDepositor, findRichText: true),
      findsNothing,
    );
    expect(find.text('1234'), findsNothing);
    for (final id in [
      'more_1',
      'revert_3',
      'cancel_4',
      'select_all',
      'confirmOne_1',
    ]) {
      expect(_control(id), findsNothing);
    }
    expect(repository.phoneReads, 0);
    final field = find.descendant(
      of: _control('search'),
      matching: find.byType(EditableText),
    );
    await tester.enterText(field, repository.firstDepositor);
    await tester.pumpAndSettle();
    expect(_control('row_1'), findsNothing);
    await tester.enterText(field, repository.firstApplicant);
    await tester.pumpAndSettle();
    expect(_control('row_1'), findsOneWidget);
  });

  testWidgets('비어 있는 필터 결과는 제목과 설명을 가운데에 표시하고 새로고침할 수 있다', (tester) async {
    final repository = await _mount(tester);
    await _tap(tester, 'filter_onsite');
    final empty = _control('empty');
    expect(empty, findsOneWidget);
    expect(tester.getCenter(empty).dx, 160);
    expect(
      find.descendant(of: empty, matching: find.byType(Text)),
      findsNWidgets(2),
    );
    await _tap(tester, 'refresh');
    expect(repository.reads, hasLength(2));
    expect(_control('empty'), findsOneWidget);
  });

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
    await _tap(tester, 'filter_onsite');
    expect(repository.reads, [(status: null, keyword: '')]);
    expect(_control('row_2'), findsNothing);
    expect(_control('confirm'), findsNothing);
    await _tap(tester, 'filter_online');
    expect(_control('row_2'), findsOneWidget);
    expect(_control('confirm'), findsNothing);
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
    await _tap(tester, 'filter_online');
    await _tap(tester, 'band_picker');
    await _tap(tester, 'band_11');
    expect(_control('row_1'), findsOneWidget);
    expect(_control('row_2'), findsNothing);
    expect(_control('row_3'), findsOneWidget);
    expect(_control('revert_3'), findsOneWidget);
    expect(
      tester.widget<AppChip>(_control('filter_online')).label,
      endsWith(' 2'),
    );
    await _tap(tester, 'select_all');
    expect(tester.widget<AppCheckbox>(_control('select_3')).checked, isFalse);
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

  testWidgets('입금 완료를 고르면 확인 대기를 섞지 않고 선택한 건만 확인 취소한다', (tester) async {
    final source = _Repository()..extra.add(_extra(5, LiveBookingStatus.paid));
    final repository = await _mount(tester, source: source);
    await _tap(tester, 'filter_online');
    await _tap(tester, 'select_3');
    expect(tester.widget<AppCheckbox>(_control('select_1')).onChanged, isNull);
    await _tap(tester, 'select_all');
    expect(_control('confirm'), findsNothing);
    await _tap(tester, 'revert_selected');
    expect(_inDialog('45,000원 (3매)'), findsOneWidget);
    expect(repository.reverted, isEmpty);
    await _closeDialog(tester);
    expect(repository.reverted, isEmpty);
    await _tap(tester, 'revert_selected');
    await _confirmDialog(tester);
    expect(repository.reverted, [3, 5]);
    expect(repository.confirmed, isEmpty);
    expect(repository.canceled, isEmpty);
    expect(_control('revert_selected'), findsNothing);
    expect(_control('select_3'), findsNothing);
    expect(_control('revert_5'), findsNothing);
  });

  for (final (status, code, result) in [
    (409, 'BOOKING_011', '취소 요청이 거절됐어요'),
    (500, 'COMMON_001', '취소 결과를 확인할 수 없어요'),
  ]) {
    testWidgets('여러 건 중 $status 응답을 받은 행만 구별하고 직접 재시도할 수 있다', (tester) async {
      final source = _Repository()
        ..extra.addAll([
          _extra(5, LiveBookingStatus.paid),
          _extra(14, LiveBookingStatus.paid),
        ])
        ..revertErrors[5] = ApiException(statusCode: status, code: code);
      await _mount(tester, source: source);
      await _tap(tester, 'select_3');
      await _tap(tester, 'select_all');
      await _tap(tester, 'revert_selected');
      await _confirmDialog(tester);
      expect(source.reverted, [3, 5]);
      expect(_control('revert_3'), findsNothing);
      expect(_control('revert_14'), findsOneWidget);
      final note = find.textContaining(result);
      expect(
        find.descendant(of: _control('row_5'), matching: note),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _control('row_14'), matching: note),
        findsNothing,
      );
      await _tap(tester, 'filter_canceled');
      await _tap(tester, 'filter_all');
      expect(note, findsOneWidget);
      expect(source.reverted, [3, 5]);
      source.revertErrors.clear();
      await _tap(tester, 'revert_5');
      expect(source.reverted, [3, 5]);
      await _confirmDialog(tester);
      expect(source.reverted, [3, 5, 5]);
      expect(note, findsNothing);
      expect(_control('revert_14'), findsOneWidget);
    });
  }

  testWidgets('확인 취소 성공 뒤 완료로 남은 행은 반영 대기로 구분하고 중복 취소를 막는다', (tester) async {
    final source = _Repository()..extra.add(_extra(5, LiveBookingStatus.paid));
    await _mount(tester, source: source);
    await _tap(tester, 'revert_5');
    await _confirmDialog(tester);
    final row = _control('row_5');
    final badge = find.descendant(of: row, matching: find.byType(AppTag));
    expect(tester.widget<AppTag>(badge).label, '취소 반영 중');
    expect(
      find.descendant(of: row, matching: find.textContaining('새로고침')),
      findsOneWidget,
    );
    expect(_control('revert_5'), findsNothing);
    expect(_control('select_5'), findsNothing);
    expect(_control('revert_3'), findsOneWidget);
    source.extra
      ..clear()
      ..add(_extra(5, LiveBookingStatus.paymentPending));
    await _tap(tester, 'refresh');
    expect(tester.widget<AppTag>(badge).label, '확인 필요');
    expect(_control('confirmOne_5'), findsOneWidget);
    expect(source.reverted, [5]);
  });

  testWidgets('응답 유실 후 권한이나 상태가 달라지면 과거 행의 안내와 취소 동작을 버린다', (tester) async {
    final source = _Repository()
      ..extra.add(_extra(5, LiveBookingStatus.paid))
      ..revertErrors[5] = const ApiException(statusCode: 500);
    await _mount(tester, source: source);
    final note = find.textContaining('취소 결과를 확인할 수 없어요');
    await _tap(tester, 'revert_5');
    await _confirmDialog(tester);
    final toast = tester.widget<SnackBar>(find.byType(SnackBar));
    await tester.pump(toast.duration);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(note, findsOneWidget);
    source.canManage = false;
    await _tap(tester, 'refresh');
    expect(note, findsNothing);
    expect(_control('revert_5'), findsNothing);
    source.canManage = true;
    await _tap(tester, 'refresh');
    expect(note, findsNothing);
    await _tap(tester, 'revert_5');
    source.extra
      ..clear()
      ..add(_extra(5, LiveBookingStatus.entered));
    await _confirmDialog(tester);
    expect(note, findsNothing);
    expect(_control('revert_5'), findsNothing);
    expect(_control('select_5'), findsNothing);
    expect(source.reverted, [5, 5]);
  });

  testWidgets('확인 창을 연 뒤 선택이나 팀이 바뀌면 같은 신청이 남아도 보내지 않는다', (tester) async {
    final repository = await _mount(tester);
    final vm = ProviderScope.containerOf(tester.element(_control('row_3')))
        .read(liveBookingProvider(8).notifier);
    await _tap(tester, 'select_3');
    final deselect = tester
        .widget<AppCheckbox>(_control('select_3'))
        .onChanged!;
    await _tap(tester, 'revert_selected');
    deselect(false);
    await _confirmDialog(tester);
    expect(repository.reverted, isEmpty);
    await _tap(tester, 'select_3');
    await _tap(tester, 'revert_selected');
    vm.filterBand((id: 11, label: '동명 밴드 (#11)'));
    await tester.pumpAndSettle();
    await _confirmDialog(tester);
    expect(_control('row_3'), findsOneWidget);
    expect(_control('revert_selected'), findsNothing);
    expect(repository.reverted, isEmpty);
  });

  testWidgets('현장 방식도 상태별로 구분하고 첫 입장 대기·무료·입장에는 결제 동작을 두지 않는다', (tester) async {
    const onsite = LiveBookingPayType.onsite;
    final source = _Repository()
      ..extra.addAll([
        _extra(5, LiveBookingStatus.paid, payType: onsite),
        _extra(6, LiveBookingStatus.onsite, payType: onsite),
        _extra(7, LiveBookingStatus.paymentPending, payType: onsite),
        _extra(8, LiveBookingStatus.paid, payType: onsite, amount: 0),
        _extra(9, LiveBookingStatus.entered, payType: onsite),
      ]);
    await _mount(tester, source: source);
    await _tap(tester, 'filter_onsite');
    expect(
      tester.widget<AppChip>(_control('filter_onsite')).label,
      endsWith(' 4'),
    );
    expect(_control('row_9'), findsNothing);
    for (final id in [6, 8]) {
      expect(_control('row_$id'), findsOneWidget);
      expect(_control('select_$id'), findsNothing);
      expect(_control('confirmOne_$id'), findsNothing);
      expect(_control('revert_$id'), findsNothing);
    }
    await _tap(tester, 'confirmOne_7');
    await _confirmDialog(tester);
    expect(source.confirmed.single, [7]);
    await _tap(tester, 'revert_5');
    await _confirmDialog(tester);
    expect(source.reverted, [5]);
    await _tap(tester, 'filter_entered');
    expect(_control('row_9'), findsOneWidget);
    expect(_control('select_all'), findsNothing);
    expect(_control('revert_9'), findsNothing);
    expect(_control('confirmOne_9'), findsNothing);
    expect(_control('cancel_9'), findsNothing);
  });

  testWidgets('입금 확인 여부에 따라 환불 안내를 나누고 취소 완료는 상태만 남긴다', (tester) async {
    final source = _Repository()
      ..extra.addAll([
        _extra(
          5,
          LiveBookingStatus.canceled,
          cancellation: LiveBookingCancelState.paymentCheckNeeded,
        ),
        _extra(
          6,
          LiveBookingStatus.canceled,
          cancellation: LiveBookingCancelState.cancelDone,
        ),
      ]);
    await _mount(tester, source: source);
    await _tap(tester, 'filter_canceled');
    expect(_control('select_all'), findsNothing);
    expect(
      find.descendant(of: _control('row_6'), matching: find.byType(AppTag)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _control('row_6'), matching: find.byType(AppButton)),
      findsNothing,
    );
    await _tap(tester, 'cancel_4');
    final refund = tester.widget<AppDialog>(find.byType(AppDialog));
    await _closeDialog(tester);
    await _tap(tester, 'cancel_5');
    final check = tester.widget<AppDialog>(find.byType(AppDialog));
    expect(check.title, isNot(refund.title));
    expect(check.message, isNot(refund.message));
    expect(check.confirmLabel, refund.confirmLabel);
    expect(source.canceled, isEmpty);
    await _confirmDialog(tester);
    expect(source.canceled, [5]);
    expect(source.reverted, isEmpty);
    expect(source.confirmed, isEmpty);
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

  testWidgets('입금·확인 취소·취소 완료 창에서 신청자와 연락처·입금자를 녹화에서 가린다', (tester) async {
    await _mount(tester);
    for (final (action, id) in [
      ('confirmOne', 1),
      ('revert', 3),
      ('cancel', 4),
    ]) {
      await _tap(tester, '${action}_$id');
      for (final value in ['관객$id', '1234', '입금자$id']) {
        final field = _inDialog(value);
        expect(field, findsOneWidget);
        expect(
          find.ancestor(of: field, matching: find.byType(MixpanelMask)),
          findsOneWidget,
          reason: '$action: $value',
        );
      }
      await _closeDialog(tester);
    }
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

  testWidgets('계좌 변경용 시트가 떠도 헤더는 유지하고 명단과 선택 버튼은 감춘다', (tester) async {
    final opener = GlobalKey();
    await _mount(
      tester,
      header: Builder(
        key: opener,
        builder: (context) => TextButton(
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            builder: (context) => const SizedBox(height: 200),
          ),
          child: const Text('test'),
        ),
      ),
    );
    final before = opener.currentContext;
    await _tap(tester, 'select_1');
    expect(_control('confirm'), findsOneWidget);
    await tester.ensureVisible(find.byKey(opener));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(opener));
    await tester.pumpAndSettle();
    expect(_control('row_1'), findsNothing);
    expect(_control('confirm'), findsNothing);
    expect(opener.currentContext, same(before));
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
    expect(_control('row_1'), findsOneWidget);
    expect(_control('confirm'), findsNothing);
    expect(opener.currentContext, same(before));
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
