import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_page_repository.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/presentation/providers/live_ticket_page_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/live_ticket_page_view_model.dart';

const _draft = LiveTicketPageDraft(
  salesLimit: 10,
  bankName: '예시 은행',
  accountNumber: '000-00',
  accountHolder: '예시',
  contactLink: 'https://example.com/contact',
  policyConfirmed: true,
);

final _page = LiveTicketPage(
  ticketPageId: 2,
  slug: 'concert',
  status: TicketSalesStatus.open,
  price: null,
  salesLimit: 10,
  appliedCount: 0,
  paidCount: 0,
  remainingCount: 10,
  canManage: true,
  autoClosesAt: DateTime.utc(2027),
  cancelDeadline: DateTime.utc(2027),
);

class _Repository implements LiveTicketPageRepository {
  int reads = 0;
  int writes = 0;
  LiveTicketPage? page;
  Object? readError;
  Object? writeError;
  Completer<void>? firstRead;
  Completer<void>? pending;

  @override
  Future<LiveTicketPage?> fetch(int concertId) async {
    reads++;
    if (reads == 1) await firstRead?.future;
    if (readError case final error?) throw error;
    return page;
  }

  @override
  Future<void> create(int concertId, LiveTicketPageDraft draft) async {
    writes++;
    await pending?.future;
    if (writeError case final error?) throw error;
    page = _page;
  }
}

void main() {
  final provider = liveTicketPageProvider(42);
  late _Repository repository;
  late ProviderContainer container;

  setUp(() {
    repository = _Repository();
    container = ProviderContainer(
      overrides: [
        liveTicketPageRepositoryProvider.overrideWithValue(repository),
      ],
    );
    // 각 테스트가 조회 시점을 정한 뒤 첫 구독을 연다.
  });
  tearDown(() => container.dispose());

  test('미개설 조회 후 주최 대표자만 생성하고, 완료할 때까지 추가 요청을 받지 않는다', () async {
    repository.firstRead = Completer<void>();
    container.listen(provider, (_, _) {});
    final vm = container.read(provider.notifier);
    expect(await vm.create(_draft, isHostLeader: true), isFalse);
    repository.firstRead!.complete();
    await container.read(provider.future);
    expect(await vm.create(_draft, isHostLeader: false), isFalse);
    repository.pending = Completer();
    final submitted = vm.create(_draft, isHostLeader: true);
    expect(await vm.create(_draft, isHostLeader: true), isFalse);
    repository.pending!.complete();
    expect(await submitted, isTrue);
    expect(await container.read(provider.future), same(_page));
    expect(await vm.create(_draft, isHostLeader: true), isFalse);
    expect(repository.writes, 1);
    expect(repository.reads, 2);
  });

  test('생성은 완료됐지만 조회가 실패하면 재생성하지 않고 GET으로 회복한다', () async {
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    final vm = container.read(provider.notifier);
    repository.readError = const NetworkException();
    expect(await vm.create(_draft, isHostLeader: true), isTrue);
    expect(container.read(provider).hasError, isTrue);
    expect(await vm.create(_draft, isHostLeader: true), isFalse);
    repository.readError = null;
    expect(await container.refresh(provider.future), same(_page));
    expect(repository.writes, 1);
  });

  test('서버의 입력 거절은 수정 후 재시도하고, 권한 거절은 재조회한다', () async {
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    final vm = container.read(provider.notifier);
    repository.writeError = const ApiException(
      statusCode: 400,
      code: 'TICKET_004',
    );
    await expectLater(
      vm.create(_draft, isHostLeader: true),
      throwsA(isA<ApiException>()),
    );
    expect(container.read(provider).hasError, isFalse);
    repository.writeError = const ApiException(
      statusCode: 403,
      code: 'AUTH_005',
    );
    await expectLater(
      vm.create(_draft, isHostLeader: true),
      throwsA(isA<ApiException>()),
    );
    expect(container.read(provider).hasError, isFalse);
    expect(await vm.create(_draft, isHostLeader: true), isFalse);
    expect(repository.writes, 2);
    repository.writeError = null;
    await container.refresh(provider.future);
    expect(await vm.create(_draft, isHostLeader: true), isTrue);
  });

  test('계정 교체 전 시작한 생성이 완료돼도 새 계정의 조회 상태를 바꾸지 않는다', () async {
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    repository.pending = Completer();
    final submitted = container
        .read(provider.notifier)
        .create(_draft, isHostLeader: true);
    final next = _Repository();
    container.updateOverrides([
      liveTicketPageRepositoryProvider.overrideWithValue(next),
    ]);
    await container.read(provider.future);
    repository.pending!.complete();
    expect(await submitted, isFalse);
    expect(container.read(provider).requireValue, isNull);
    expect(next.reads, 1);
    expect(repository.reads, 1);
  });
}
