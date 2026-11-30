import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_preview_actor_overrides.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_preview_session_provider.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_settings_providers.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_account_owner_view_model.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_page_view_model.dart';
import 'package:highfive/features/ticketing/presentation/view_models/ticket_preview_session.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_page_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/local_ticket_account_owner_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_settings_repository.dart';
import 'package:highfive/features/ticketing/data/repositories/fixture_ticket_roster_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';
import 'package:highfive/features/ticketing/models/ticket_account_owner.dart';
import 'package:highfive/features/ticketing/models/ticket_application_page.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/models/ticket_schedule.dart';
import 'package:highfive/features/ticketing/models/ticket_settings.dart';

TicketSettingsDraft _draft() => TicketSettingsDraft(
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

void main() {
  late DateTime now;
  late TicketPreviewSession session;

  setUp(() {
    now = DateTime(2026, 11, 28);
    final pages = PreviewTicketPageRepository();
    addTearDown(pages.dispose);
    final owners = LocalTicketAccountOwnerRepository();
    addTearDown(owners.dispose);
    final roster = FixtureTicketRosterRepository(
      owners,
      isCurrent: (_) => true,
      now: () => now,
    );
    addTearDown(roster.dispose);
    session = TicketPreviewSession(
      pages,
      TicketSettingsStore((
        concertId: ticketPreviewConcertId,
        actorId: ticketPreviewActorId,
        role: TicketRole.organizer,
      )),
      owners,
      TicketSalesRepository(now: () => now),
      roster,
      now: () => now,
    );
    session.bindRoute(() => true);
  });
  tearDown(() => session.dispose());

  for (final action in [TicketSalesAction.pause, TicketSalesAction.close]) {
    test('실제 Provider 재진입은 $action 판매 상태와 담당자·페이지를 보존한다', () async {
      final container = ProviderContainer(
        overrides: [
          ticketPreviewSessionProvider.overrideWith(
            (ref) => createTicketPreviewSession(ref)..bindRoute(() => true),
          ),
          ticketSettingsClockProvider.overrideWithValue(
            () => DateTime(2026, 11, 28),
          ),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        ticketPreviewSessionProvider,
        (_, _) {},
      );
      final previous = subscription.read();
      previous.selectActor('demo-host');
      previous.settings.save(_draft());
      final page = await previous.pages.create(previous.pageScope);
      previous.accountOwners.assign(previous.scope, 'demo-member-a');
      final status = previous.sales.change(
        previous.pageScope,
        previous.operationalSchedule,
        action,
      );
      subscription.close();
      await container.pump();
      final reopenedSubscription = container.listen(
        ticketPreviewSessionProvider,
        (_, _) {},
      );
      addTearDown(reopenedSubscription.close);
      final reopened = reopenedSubscription.read();

      expect(reopened, isNot(same(previous)));
      expect(reopened.actorId, 'demo-guest');
      reopened.selectActor('demo-host');
      expect(await reopened.pages.find(reopened.pageScope), same(page));
      expect(
        reopened.accountOwners.read(reopened.scope).owner?.id,
        'demo-member-a',
      );
      expect(
        reopened.sales.read(reopened.pageScope, reopened.operationalSchedule),
        status,
      );
      if (action == TicketSalesAction.close) {
        expect(
          reopened.sales.change(
            reopened.pageScope,
            reopened.operationalSchedule,
            TicketSalesAction.resume,
          ),
          TicketSalesStatus.closed,
        );
      }
      reopened.selectActor('demo-member-a');
      expect(
        reopened
            .requireOnlineDepositActor(reopened.scope)
            .canConfirmOnlineDeposit,
        isTrue,
      );
      expect(
        () => previous.settings.save(_draft()),
        throwsA(isA<TicketPreviewAccessDenied>()),
      );
    });
  }

  test('설정을 읽지 않고 폐기한 세션은 이후 첫 설정 접근도 거부한다', () async {
    final container = ProviderContainer(
      overrides: [
        ticketSettingsClockProvider.overrideWithValue(
          () => DateTime(2026, 11, 28),
        ),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(
      ticketPreviewSessionProvider,
      (_, _) {},
    );
    final previous = subscription.read();
    previous.selectActor('demo-host');
    subscription.close();
    await container.pump();

    expect(
      () => previous.settings.save(_draft()),
      throwsA(isA<TicketPreviewAccessDenied>()),
    );
    final nextSubscription = container.listen(
      ticketPreviewSessionProvider,
      (_, _) {},
    );
    addTearDown(nextSubscription.close);
    final next = nextSubscription.read()..selectActor('demo-host');
    expect(next.settings.read(), isNull);
  });

  test('왕복 전환 후 이전 저장소와 페이지 구독은 되살아나지 않는다', () async {
    session.selectActor('demo-host');
    session.settings.save(_draft());
    final host = session.pageScope;
    final ownerScope = session.scope;
    final pages = session.pages;
    final owners = session.accountOwners;
    final sales = session.sales;
    final settings = session.settings;
    final schedule = session.operationalSchedule;
    final oldEvents = <TicketApplicationPage>[];
    final oldSubscription = pages.watch(host).listen(oldEvents.add);
    addTearDown(oldSubscription.cancel);
    session.selectActor('demo-member-a');
    session.selectActor('demo-host');

    expect(() => pages.create(host), throwsA(isA<TicketPageFailure>()));
    expect(() => pages.find(host), throwsA(isA<TicketPageFailure>()));
    expect(() => pages.watch(host), throwsA(isA<TicketPageFailure>()));
    expect(
      () => owners.assign(ownerScope, 'demo-member-a'),
      throwsA(isA<TicketAccountOwnerException>()),
    );
    expect(
      () => owners.revoke(ownerScope),
      throwsA(isA<TicketAccountOwnerException>()),
    );
    expect(
      () => sales.change(host, schedule, TicketSalesAction.pause),
      throwsA(isA<TicketPreviewAccessDenied>()),
    );
    expect(
      () => settings.save(_draft()),
      throwsA(isA<TicketSettingsFailure>()),
    );
    final newEvents = <TicketApplicationPage>[];
    final subscription = session.pages.watch(host).listen(newEvents.add);
    addTearDown(subscription.cancel);
    final page = await session.pages.create(host);

    expect(oldEvents, isEmpty);
    expect(newEvents, [page]);
    expect(await session.pages.find(host), same(page));
  });

  test('조회 도중 왕복 전환하면 이전 세대의 비동기 결과를 버린다', () async {
    session.selectActor('demo-host');
    final result = session.pages.find(session.pageScope);
    final denied = expectLater(result, throwsA(isA<TicketPageFailure>()));
    session.selectActor('demo-member-a');
    session.selectActor('demo-host');

    await denied;
    expect(await session.pages.find(session.pageScope), isNull);
  });

  test('이전 페이지 구독은 왕복 전환 뒤 새 세대의 생성 이벤트를 받지 않는다', () async {
    session.selectActor('demo-host');
    session.settings.save(_draft());
    final oldEvents = <TicketApplicationPage>[];
    final oldSubscription = session.pages
        .watch(session.pageScope)
        .listen(oldEvents.add);
    addTearDown(oldSubscription.cancel);
    session.selectActor('demo-member-a');
    session.selectActor('demo-host');
    final newEvents = <TicketApplicationPage>[];
    final subscription = session.pages
        .watch(session.pageScope)
        .listen(newEvents.add);
    addTearDown(subscription.cancel);

    final page = await session.pages.create(session.pageScope);

    expect(oldEvents, isEmpty);
    expect(newEvents, [page]);
  });

  test('화면 폐기 전 보관된 VM의 명령도 왕복 전환 후 거부된다', () async {
    session.selectActor('demo-host');
    session.settings.save(_draft());
    final container = ProviderContainer(
      overrides: ticketPreviewActorOverrides(session),
    );
    addTearDown(container.dispose);
    final pageProvider = ticketPageViewModelProvider(session.pageScope);
    final ownerProvider = ticketAccountOwnerProvider(session.scope);
    final pageSubscription = container.listen(pageProvider, (_, _) {});
    final ownerSubscription = container.listen(ownerProvider, (_, _) {});
    addTearDown(pageSubscription.close);
    addTearDown(ownerSubscription.close);
    await container.read(pageProvider.future);
    final pageModel = container.read(pageProvider.notifier);
    final ownerModel = container.read(ownerProvider.notifier);
    ownerModel.select('demo-member-a');
    expect(container.read(ownerProvider).canAssign, isTrue);
    session.selectActor('demo-member-a');
    session.selectActor('demo-host');

    ownerModel.assign();
    await pageModel.create();

    expect(
      container.read(ownerProvider).failure,
      TicketAccountOwnerFailure.forbidden,
    );
    expect(
      container.read(pageProvider).requireValue.failure,
      TicketPageFailureReason.forbidden,
    );
    expect(session.accountOwners.read(session.scope).owner, isNull);
    expect(await session.pages.find(session.pageScope), isNull);
    session.accountOwners.assign(session.scope, 'demo-member-b');
    ownerModel.revoke();
    expect(
      container.read(ownerProvider).failure,
      TicketAccountOwnerFailure.forbidden,
    );
    expect(
      session.accountOwners.read(session.scope).owner?.id,
      'demo-member-b',
    );
  });

  test('설정 없는 페이지 생성은 거부되어 판매 시계 없는 페이지가 남지 않는다', () async {
    session.selectActor('demo-host');

    expect(
      () => session.pages.create(session.pageScope),
      throwsA(
        isA<TicketPageFailure>().having(
          (error) => error.reason,
          'reason',
          TicketPageFailureReason.unavailable,
        ),
      ),
    );

    expect(await session.pages.find(session.pageScope), isNull);
  });

  test('행위자를 바꾸고 돌아와도 공연 페이지와 저장한 판매 일정이 유지된다', () async {
    session.selectActor('demo-host');
    final draft = _draft();
    session.settings.save(draft);
    final page = await session.pages.create(session.pageScope);

    session.selectActor('demo-member-a');
    expect(await session.pages.find(session.pageScope), same(page));
    expect(
      session.settings.readSchedule,
      throwsA(isA<TicketSettingsFailure>()),
    );
    session.selectActor('demo-host');

    expect(await session.pages.find(session.pageScope), same(page));
    expect(
      session.operationalSchedule.registrationClosesAt,
      draft.registrationClosesAt,
    );
    expect(
      session.operationalSchedule.performanceStartsAt,
      draft.performanceStartsAt,
    );
  });

  test('행위자 전환 전의 주최자 콜백은 모든 쓰기 경계에서 거부된다', () {
    session.selectActor('demo-host');
    session.settings.save(_draft());
    final host = session.pageScope;
    final ownerScope = session.scope;
    final schedule = session.operationalSchedule;
    session.accountOwners.assign(ownerScope, 'demo-member-a');
    session.selectActor('demo-member-b');

    expect(() => session.pages.create(host), throwsA(isA<TicketPageFailure>()));
    expect(
      () => session.settings.save(_draft()),
      throwsA(isA<TicketSettingsFailure>()),
    );
    expect(
      () => session.sales.change(host, schedule, TicketSalesAction.pause),
      throwsA(isA<TicketPreviewAccessDenied>()),
    );
    expect(
      () => session.accountOwners.assign(ownerScope, 'demo-member-b'),
      throwsA(isA<TicketAccountOwnerException>()),
    );
    expect(
      () => session.accountOwners.revoke(ownerScope),
      throwsA(isA<TicketAccountOwnerException>()),
    );
  });

  test('계좌 주인은 입금 capability만 받고 주최 설정이나 재지정 권한은 얻지 않는다', () {
    session.selectActor('demo-host');
    session.accountOwners.assign(session.scope, 'demo-member-a');
    session.selectActor('demo-member-a');

    final actor = session.requireOnlineDepositActor(session.scope);

    expect(actor.role, TicketRole.member);
    expect(actor.canManageAccountOwner, isFalse);
    expect(session.settings.canEdit, isFalse);
    expect(
      () => session.accountOwners.assign(session.scope, 'demo-member-b'),
      throwsA(isA<TicketAccountOwnerException>()),
    );
  });

  test('교체와 해제 후 보관된 입금 실행 범위는 최신 권한으로 거부된다', () {
    session.selectActor('demo-host');
    session.accountOwners.assign(session.scope, 'demo-member-a');
    session.selectActor('demo-member-a');
    final previousScope = session.scope;
    expect(
      session.requireOnlineDepositActor(previousScope).actorId,
      'demo-member-a',
    );
    session.selectActor('demo-host');
    session.accountOwners.assign(session.scope, 'demo-member-b');
    session.accountOwners.revoke(session.scope);
    session.selectActor('demo-member-a');

    expect(
      () => session.requireOnlineDepositActor(previousScope),
      throwsA(isA<TicketPreviewAccessDenied>()),
    );
  });

  test('요청에 주최 역할을 위조하거나 다른 공연을 넣어도 권한이 생기지 않는다', () {
    session.selectActor('demo-member-a');
    for (final scope in [
      (
        concertId: ticketPreviewConcertId,
        actorId: 'demo-member-a',
        role: TicketRole.organizer,
      ),
      (
        concertId: 'unknown-concert',
        actorId: 'demo-member-a',
        role: TicketRole.member,
      ),
      (
        concertId: ticketPreviewConcertId,
        actorId: 'demo-host',
        role: TicketRole.organizer,
      ),
    ]) {
      expect(
        () => session.pages.find(scope),
        throwsA(isA<TicketPageFailure>()),
      );
    }
    expect(
      () => session.selectActor('unknown-fixture'),
      throwsA(isA<TicketPreviewAccessDenied>()),
    );
    expect(session.actorId, 'demo-member-a');
  });

  test('외부인 기본 세션은 페이지와 입금 권한을 얻지 못한다', () {
    expect(
      () => session.pages.find(session.pageScope),
      throwsA(isA<TicketPageFailure>()),
    );
    expect(
      () => session.requireOnlineDepositActor(session.scope),
      throwsA(isA<TicketPreviewAccessDenied>()),
    );
    expect(session.accountOwners.read(session.scope).members, isEmpty);
  });

  test('판매 상태가 행위자 전환 뒤 유지되고 저장된 마감 시각으로 자동 마감한다', () {
    session.selectActor('demo-host');
    session.settings.save(_draft());
    final host = session.pageScope;
    final schedule = session.operationalSchedule;
    session.sales.change(host, schedule, TicketSalesAction.pause);
    session.selectActor('demo-guest');
    session.selectActor('demo-host');
    expect(session.sales.read(host, schedule), TicketSalesStatus.paused);
    now = _draft().registrationClosesAt!;
    final fakeLaterClock = TicketSchedule(
      registrationClosesAt: DateTime(2028),
      performanceStartsAt: DateTime(2028),
      performanceEndsAt: DateTime(2028),
      refundClosesAt: DateTime(2028),
    );

    final result = session.sales.read(host, fakeLaterClock);

    expect(result, TicketSalesStatus.closed);
  });
}
