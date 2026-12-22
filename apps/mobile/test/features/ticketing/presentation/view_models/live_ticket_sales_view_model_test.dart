import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_page_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_page_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_sales_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/live_ticket_page_view_model.dart';
import 'package:highfive/features/ticketing/presentation/view_models/live_ticket_sales_view_model.dart';

LiveTicketPage _page(
  TicketSalesStatus status, {
  bool manager = true,
  String slug = 'original',
}) => LiveTicketPage(
  ticketPageId: 41,
  slug: slug,
  status: status,
  price: null,
  salesLimit: 48,
  appliedCount: 0,
  paidCount: 0,
  remainingCount: 48,
  canManage: manager,
  autoClosesAt: DateTime.utc(2027),
  cancelDeadline: DateTime.utc(2027),
);

class _Pages extends Fake implements LiveTicketPageRepository {
  LiveTicketPage page = _page(TicketSalesStatus.open);
  int reads = 0;
  bool fail = false;
  @override
  Future<LiveTicketPage?> fetch(int concertId) async {
    reads++;
    if (fail) throw StateError('read');
    return page;
  }
}

class _Sales extends Fake implements LiveTicketSalesRepository {
  Completer<void>? pending;
  bool failRecreate = false;
  int recreations = 0;
  final actions = <TicketSalesAction>[];

  @override
  Future<void> changeSales(int concertId, TicketSalesAction action) async {
    actions.add(action);
    await pending?.future;
  }

  @override
  Future<void> recreate(int concertId, LiveTicketPageDraft draft) async {
    recreations++;
    if (failRecreate) throw TimeoutException('POST');
  }
}

const _draft = LiveTicketPageDraft(
  salesLimit: 48,
  bankName: '테스트',
  accountNumber: '1234',
  accountHolder: '예시',
  policyConfirmed: true,
);

void main() {
  final pageProvider = liveTicketPageProvider(1);
  final salesProvider = liveTicketSalesProvider(1);
  late _Pages pages;
  late _Sales sales;
  late ProviderContainer container;
  late LiveTicketSalesViewModel vm;

  setUp(() {
    pages = _Pages();
    sales = _Sales();
    container = ProviderContainer.test(
      overrides: [
        liveTicketPageRepositoryProvider.overrideWithValue(pages),
        liveTicketSalesRepositoryProvider.overrideWithValue(sales),
      ],
    );
    container.listen(pageProvider, (_, _) {});
    container.listen(salesProvider, (_, _) {});
    vm = container.read(salesProvider.notifier);
  });

  test('중복 탭은 한 번만 전송하고 재조회 후 이전 페이지의 상태 전환은 거절한다', () async {
    final original = (await container.read(pageProvider.future))!;
    sales.pending = Completer<void>();
    final command = vm.change(original, TicketSalesAction.pause);
    expect(await vm.change(original, TicketSalesAction.pause), isFalse);
    pages.page = _page(TicketSalesStatus.paused);
    sales.pending!.complete();
    expect(await command, isTrue);
    expect(pages.reads, 2);
    expect(await vm.change(original, TicketSalesAction.close), isFalse);
    expect(await vm.change(pages.page, TicketSalesAction.pause), isFalse);
    expect(sales.actions, [TicketSalesAction.pause]);
  });

  test('재생성 응답이 끊겨도 서버에서 변경된 slug를 읽고 POST를 반복하지 않는다', () async {
    pages.page = _page(TicketSalesStatus.closed);
    final closed = (await container.refresh(pageProvider.future))!;
    sales.failRecreate = true;
    pages.page = _page(TicketSalesStatus.open, slug: 'replacement');
    expect(await vm.recreate(closed, _draft), isFalse);
    expect(container.read(pageProvider).requireValue!.slug, 'replacement');
    expect(await vm.recreate(closed, _draft), isFalse);
    expect(await vm.recreate(pages.page, _draft), isFalse);
    expect(sales.recreations, 1);
  });

  test('명령 성공 뒤 조회에 실패하면 GET을 복구하기 전까지 이전 화면 쓰기를 거부한다', () async {
    final original = (await container.read(pageProvider.future))!;
    pages.fail = true;
    expect(await vm.change(original, TicketSalesAction.close), isTrue);
    expect(container.read(pageProvider).hasError, isTrue);
    expect(await vm.change(original, TicketSalesAction.close), isFalse);
    expect(sales.actions, [TicketSalesAction.close]);
  });

  test('관리 권한이 없으면 판매 명령을 전송하지 않는다', () async {
    pages.page = _page(TicketSalesStatus.open, manager: false);
    final readOnly = (await container.refresh(pageProvider.future))!;
    expect(await vm.change(readOnly, TicketSalesAction.close), isFalse);
    expect(sales.actions, isEmpty);
  });

  test('이전 세션에서 완료된 쓰기 응답은 다음 세션의 데이터를 다시 읽지 않는다', () async {
    final page = (await container.read(pageProvider.future))!;
    sales.pending = Completer<void>();
    final writing = vm.change(page, TicketSalesAction.pause);
    container.invalidate(salesProvider);
    await container.pump();
    sales.pending!.complete();
    expect(await writing, isFalse);
    expect(pages.reads, 1);
    expect(container.read(salesProvider).hasValue, isTrue);
  });
}
