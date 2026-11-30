import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:highfive/features/ticketing/data/repositories/fixture_ticket_roster_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_roster_scope.dart';
import 'package:highfive/features/ticketing/models/ticket_refund_detail.dart';
import 'package:highfive/features/ticketing/models/ticket_schedule.dart';
import 'package:highfive/features/ticketing/models/ticket_settings.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_account_owner_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_roster_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_deposit_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_reversal_providers.dart';

/// 기존 명단 시나리오에도 명시적인 합성 공연 수명을 제공한다.
FixtureTicketRosterRepository rosterFixture(
  LocalTicketAccountOwnerRepository authority, {
  bool Function(TicketRosterScope)? isCurrent,
}) {
  final repository = FixtureTicketRosterRepository(
    authority,
    isCurrent: isCurrent ?? ((_) => true),
    schedule: MutableTicketSchedule(),
    now: () => DateTime(2026, 11, 28),
  );
  return repository;
}

class MutableTicketSchedule implements TicketScheduleSource {
  DateTime end = DateTime(2027, 1, 12, 21);
  bool available = true;

  @override
  TicketSchedule? readSchedule() => available
      ? TicketSchedule(
          registrationClosesAt: DateTime(2027, 1, 12, 18),
          performanceStartsAt: DateTime(2027, 1, 12, 19),
          performanceEndsAt: end,
          refundClosesAt: DateTime(2027, 1, 12, 17),
        )
      : null;
}

TicketSettingsDraft rosterSettingsDraft() => TicketSettingsDraft(
  price: '10000',
  capacity: '100',
  account: TicketDemoAccount.sample,
  contact: TicketDemoContact.sample,
  performanceStartsAt: DateTime(2027, 1, 12, 19),
  performanceEndsAt: DateTime(2027, 1, 12, 21),
  registrationClosesAt: DateTime(2027, 1, 12, 18),
  refundClosesAt: DateTime(2027, 1, 12, 17),
  refundPolicy: '합성 공연 환불 규정',
);

FixtureTicketRosterRepository createRosterFixture(Ref ref) {
  final repository = FixtureTicketRosterRepository(
    ref.watch(ticketAccountOwnerRepositoryProvider),
    isCurrent: (_) => true, // 합성 컴포넌트 fixture의 명시적 방문.
    schedule: MutableTicketSchedule(),
    now: () => DateTime(2026, 11, 28),
  );
  ref.onDispose(repository.dispose);
  return repository;
}

/// Provider가 소유한 저장소는 Provider의 dispose에서만 닫는다.
/// 테스트는 컨테이너만 소유하며 위젯 해제 뒤 외부 컨테이너를 닫는다.
Future<void> closeRosterFixtures(WidgetTester tester) async {
  final external = <ProviderContainer>{};
  for (final element in find.byType(UncontrolledProviderScope).evaluate()) {
    var ownedByWidget = false;
    element.visitAncestorElements((parent) {
      // ProviderScope는 자신의 컨테이너로 UncontrolledProviderScope를 직접 만든다.
      ownedByWidget = parent.widget is ProviderScope;
      return false;
    });
    if (!ownedByWidget) {
      external.add((element.widget as UncontrolledProviderScope).container);
    }
  }
  await tester.pumpWidget(const SizedBox.shrink());
  for (final container in external) {
    container.dispose();
  }
  await tester.pump();
}

/// 로컬 단위 테스트가 명시한 합성 방문이다. 런타임의 기본 provider가 아니다.
TicketRefundDetail openFixtureRefund(
  FixtureTicketRosterRepository repository,
  TicketRosterScope scope,
  String id,
) => repository.openRefund(scope, id, isCurrentVisit: () => true);

/// 경로가 없는 순수 상태/컴포넌트 테스트만 원본 fixture를 명시적으로 주입한다.
List<Override> rosterFixtureOverrides({
  bool roster = true,
  bool deposit = true,
  bool reversal = true,
}) => [
  ticketRosterStoreProvider.overrideWith(createRosterFixture),
  if (roster)
    ticketRosterRepositoryProvider.overrideWith(
      (ref) => ref.watch(ticketRosterStoreProvider),
    ),
  if (deposit)
    ticketDepositRepositoryProvider.overrideWith(
      (ref) => ref.watch(ticketRosterStoreProvider),
    ),
  if (reversal)
    ticketReversalRepositoryProvider.overrideWith(
      (ref) => ref.watch(ticketRosterStoreProvider),
    ),
];
