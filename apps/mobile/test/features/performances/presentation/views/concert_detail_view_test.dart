import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/performances/data/repositories/concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/models/concert_participant.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_management_providers.dart';
import 'package:highfive/features/performances/presentation/views/concert_detail_view.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_info_tab.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_page_header.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_participants_preview.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_skeleton.dart';
import 'package:highfive/shared/widgets/app_tab_list.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/empty_view.dart';
import 'package:highfive/shared/widgets/loading_view.dart';
import 'package:highfive/shared/widgets/show/show_header.dart';
import 'package:highfive/shared/widgets/show/show_lineup_item.dart';
import 'package:highfive/shared/widgets/show/show_team_avatar.dart';

/// 응답 시점을 테스트가 정한다.
class _PendingConcertRepository implements ConcertRepository {
  final response = Completer<ConcertDetail>();

  @override
  Future<ConcertDetail> fetchDetail(int concertId) => response.future;
}

class _ControlledConcertRepository implements ConcertRepository {
  var calls = 0;
  Future<ConcertDetail> Function() respond = () async =>
      FakeConcertRepository.sample;

  @override
  Future<ConcertDetail> fetchDetail(int concertId) {
    calls++;
    return respond();
  }
}

class _ControlledParticipantsRepository
    implements ConcertParticipantsRepository {
  var calls = 0;
  Future<List<ConcertParticipant>> Function() respond = () async =>
      FakeConcertParticipantsRepository.sample;

  @override
  Future<ConcertRoster> fetchParticipants(int concertId) {
    calls++;
    return respond().then(ConcertRoster.new);
  }
}

Future<void> _pump(
  WidgetTester tester, {
  ConcertRepository? concerts,
  ConcertParticipantsRepository? participants,
  int? concertId = 12,
  VoidCallback? onBack,
  VoidCallback? onEdit,
  Widget Function(ConcertDetail concert)? ticketTabBuilder,
  RefreshCallback? onRefreshOverview,
  Widget Function(ConcertDetail concert)? feedTabBuilder,
  VoidCallback? onWriteFeedPost,
  Future<void> Function(int)? onBandTap,
  Widget Function(ConcertDetail concert)? scheduleTabBuilder,
  VoidCallback? onAddSchedule,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        concertManagementRepositoryProvider.overrideWith(
          (ref) => FakeConcertManagementRepository(
            ref.watch(concertRepositoryProvider),
            ref.watch(concertParticipantsRepositoryProvider),
          ),
        ),
        concertRepositoryProvider.overrideWithValue(
          concerts ?? FakeConcertRepository(),
        ),
        concertParticipantsRepositoryProvider.overrideWithValue(
          participants ?? FakeConcertParticipantsRepository(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: ConcertDetailView(
          concertId: concertId,
          onBack: onBack ?? () {},
          onEdit: onEdit,
          ticketTabBuilder: ticketTabBuilder,
          ticketOverviewBuilder: onRefreshOverview == null
              ? null
              : (_) => const SizedBox(),
          onRefreshOverview: onRefreshOverview,
          feedTabBuilder: feedTabBuilder,
          onWriteFeedPost: onWriteFeedPost,
          onBandTap: onBandTap,
          scheduleTabBuilder: scheduleTabBuilder,
          onAddSchedule: onAddSchedule,
          clock: () => DateTime(2026, 11, 28),
        ),
      ),
    ),
  );
  // 공연 상세와 참여 밴드 응답(마이크로태스크)을 차례로 반영한다. 시간을 흘려 자동 재시도를 부르지 않는다.
  await tester.pump();
  await tester.pump();
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(ConcertDetailView)));

Finder _actionOf(Key key) =>
    find.descendant(of: find.byKey(key), matching: find.byType(AppButton));

Finder _tab(ConcertPageTab tab) => find
    .descendant(of: find.byType(AppTabList), matching: find.byType(InkWell))
    .at(tab.index);

void main() {
  testWidgets('정보 탭을 당기면 기존 화면을 유지하며 상세·참여자·판매 카드를 한 번만 갱신한다', (tester) async {
    final sample = FakeConcertRepository.sample.copyWith(
      status: ConcertStatus.selling,
    );
    final concerts = _ControlledConcertRepository()
      ..respond = () async => sample;
    final participants = _ControlledParticipantsRepository();
    var overview = 0;
    await _pump(
      tester,
      concerts: concerts,
      participants: participants,
      onRefreshOverview: () async {
        overview++;
      },
    );
    await tester.pumpAndSettle();
    final header = tester.element(find.byType(ConcertPageHeader));
    final detail = Completer<ConcertDetail>();
    concerts.respond = () => detail.future;
    final scroll = find.byType(CustomScrollView);
    await tester.drag(scroll, const Offset(0, 570));
    await tester.pump();
    // 당김이 끝나 로딩 표시가 고정되는 애니메이션을 진행한다.
    await tester.pump(kThemeAnimationDuration);
    expect(concerts.calls, 2);
    expect(participants.calls, 2);
    expect(overview, 1);
    expect(find.byType(LoadingView), findsNothing);
    expect(tester.element(find.byType(ConcertPageHeader)), same(header));
    detail.complete(sample.copyWith(title: '새로운 공연'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ConcertPageHeader>(find.byType(ConcertPageHeader))
          .detail
          .title,
      '새로운 공연',
    );
    await tester.tap(_tab(ConcertPageTab.feed));
    await tester.pumpAndSettle();
    await tester.drag(scroll, const Offset(0, 570));
    await tester.pumpAndSettle();
    expect(concerts.calls, 2);
    expect(participants.calls, 2);
    expect(overview, 1);
  });

  testWidgets('공연 헤더와 모든 탭은 같은 안전 영역을 쓰고 접기 전환에도 선택을 유지한다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678)
      ..viewPadding = const FakeViewPadding(right: 84, bottom: 34)
      ..padding = const FakeViewPadding(right: 84, bottom: 34);
    addTearDown(tester.view.reset);
    const ticket = ValueKey('testTicket');
    const schedule = ValueKey('testSchedule');
    const feed = ValueKey('testFeed');
    await _pump(
      tester,
      ticketTabBuilder: (_) => const SizedBox(key: ticket, height: 80),
      scheduleTabBuilder: (_) =>
          const SliverToBoxAdapter(child: SizedBox(key: schedule, height: 80)),
      feedTabBuilder: (_) =>
          const SliverToBoxAdapter(child: SizedBox(key: feed, height: 80)),
      onAddSchedule: () {},
      onWriteFeedPost: () {},
    );
    void check(Finder target, double left, double right) {
      final bounds = tester.getRect(target);
      expect(bounds.left, left);
      expect(bounds.right, right);
    }

    check(find.byType(AppTabList), 0, 382);
    check(find.byType(ConcertPageHeader), 20, 362);
    check(find.byType(ConcertInfoTab), 0, 382);
    for (final (tab, key, action) in [
      (ConcertPageTab.feed, feed, ConcertDetailView.writeFeedPostKey),
      (ConcertPageTab.schedule, schedule, ConcertDetailView.addScheduleKey),
      (ConcertPageTab.tickets, ticket, null),
    ]) {
      await tester.tap(_tab(tab));
      await tester.pumpAndSettle();
      check(find.byKey(key), 0, 382);
      if (action != null) {
        final button = tester.getRect(find.byKey(action));
        expect(button.right, lessThanOrEqualTo(382));
        expect(button.bottom, lessThanOrEqualTo(644));
      }
    }
    tester.view
      ..viewPadding = const FakeViewPadding(left: 84, bottom: 34)
      ..padding = const FakeViewPadding(left: 84, bottom: 34);
    await tester.pumpAndSettle();
    check(find.byType(ConcertPageHeader), 104, 446);
    check(find.byType(AppTabList), 84, 466);
    check(find.byKey(ticket), 84, 466);
    tester.view
      ..physicalSize = const Size(669, 951)
      ..viewPadding = const FakeViewPadding(bottom: 34)
      ..padding = const FakeViewPadding(bottom: 34);
    await tester.pumpAndSettle();
    check(find.byType(AppTabList), 0, 669);
    check(find.byKey(ticket), 0, 669);
  });

  testWidgets('일정 탭은 일정 기능이 준 내용을 보이고, 그 탭에서만 일정 등록 버튼을 띄운다', (tester) async {
    const tabKey = ValueKey('scheduleTab');
    var added = 0;
    await _pump(
      tester,
      scheduleTabBuilder: (concert) =>
          const SliverToBoxAdapter(child: SizedBox(key: tabKey, height: 10)),
      onAddSchedule: () => added++,
    );
    expect(find.byKey(ConcertDetailView.addScheduleKey), findsNothing);

    await tester.tap(_tab(ConcertPageTab.schedule));
    // 떠 있는 버튼이 나타나는 애니메이션이 끝나야 눌린다.
    await tester.pumpAndSettle();
    expect(find.byKey(tabKey), findsOneWidget);
    await tester.tap(find.byKey(ConcertDetailView.addScheduleKey));
    expect(added, 1);

    await tester.tap(_tab(ConcertPageTab.feed));
    await tester.pumpAndSettle();
    expect(find.byKey(tabKey), findsNothing);
    expect(find.byKey(ConcertDetailView.addScheduleKey), findsNothing);
  });

  testWidgets('일정 등록 화면이 없으면 일정 탭에 버튼을 띄우지 않는다', (tester) async {
    await _pump(tester);
    await tester.tap(_tab(ConcertPageTab.schedule));
    await tester.pump();
    expect(find.byKey(ConcertDetailView.addScheduleKey), findsNothing);
  });

  testWidgets('참여자는 머리·탭과 정보 탭의 공연 정보·참여 밴드를 본다', (tester) async {
    await _pump(tester);

    expect(find.byType(ConcertPageHeader), findsOneWidget);
    expect(tester.widget<AppTabList>(find.byType(AppTabList)).labels, [
      ConcertPageTab.info.label,
      ConcertPageTab.feed.label,
      ConcertPageTab.schedule.label,
    ]);
    expect(find.byType(ConcertInfoTab), findsOneWidget);
    expect(
      tester
          .widgetList<ShowHeaderInfoRow>(find.byType(ShowHeaderInfoRow))
          .map((row) => row.value),
      ['2026.12.20 (일)', '미정', '홍대 롤링홀', '500,000원'],
    );
    expect(
      tester
          .widgetList<ShowTeamAvatar>(find.byType(ShowTeamAvatar))
          .where((avatar) => !avatar.recruiting)
          .map((avatar) => avatar.name),
      FakeConcertParticipantsRepository.sample.map((team) => team.name),
    );
  });

  testWidgets('스크롤 중 보이지 않는 라인업을 매 프레임 다시 그리지 않는다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 720);
    addTearDown(tester.view.reset);
    final participants = _ControlledParticipantsRepository()
      ..respond = () async => [
        for (final team in FakeConcertParticipantsRepository.sample)
          team.copyWith(setlistTotalCount: 2),
      ];
    await _pump(tester, participants: participants);
    await tester.pumpAndSettle();
    final scroll = find.byType(CustomScrollView);
    final lineup = find.byType(ShowLineupItem).last;
    final item = tester.renderObject(lineup);
    final before = tester.getTopLeft(lineup).dy;
    var paints = 0;
    final previous = debugOnProfilePaint;
    debugOnProfilePaint = (object) {
      previous?.call(object);
      if (identical(object, item)) paints++;
    };
    try {
      await tester.drag(scroll, const Offset(0, -100));
      await tester.pumpAndSettle();
    } finally {
      debugOnProfilePaint = previous;
    }
    final after = tester.getTopLeft(lineup).dy;
    expect(after, lessThan(before));
    expect(after, greaterThan(tester.getBottomLeft(scroll).dy));
    expect(paints, 0);
    expect(participants.calls, 1);
  });

  testWidgets('새로고침 중 기존 화면과 위치를 유지하고 참여 팀 변경만 반영한다', (tester) async {
    final concerts = _ControlledConcertRepository();
    final participants = _ControlledParticipantsRepository();
    await _pump(tester, concerts: concerts, participants: participants);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -120));
    await tester.pumpAndSettle();
    final header = tester.widget<ConcertPageHeader>(
      find.byType(ConcertPageHeader),
    );
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    final offset = position.pixels;
    expect(offset, greaterThan(0));
    final detail = Completer<ConcertDetail>();
    final roster = Completer<List<ConcertParticipant>>();
    concerts.respond = () => detail.future;
    participants.respond = () => roster.future;
    final container = _container(tester);
    container.invalidate(concertDetailProvider(12));
    container.invalidate(concertParticipantsProvider(12));
    await tester.pump();
    await tester.pump();

    void checkStable() {
      expect(
        tester.widget<ConcertPageHeader>(find.byType(ConcertPageHeader)),
        same(header),
      );
      expect(find.byType(LoadingView), findsNothing);
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable).first).position,
        same(position),
      );
      expect(position.pixels, offset);
    }

    checkStable();
    expect(find.byType(ShowTeamAvatar), findsWidgets);
    final teams = FakeConcertParticipantsRepository.sample;
    final changed = teams.last.copyWith(name: '새 팀');
    roster.complete([teams.first, changed]);
    await tester.pump();
    await tester.pump();
    checkStable();
    expect(
      tester
          .widgetList<ShowTeamAvatar>(find.byType(ShowTeamAvatar))
          .map((avatar) => avatar.name),
      contains(changed.name),
    );
    detail.complete(FakeConcertRepository.sample.copyWith());
    await tester.pump();
    await tester.pump();
    checkStable();
    expect(concerts.calls, 2);
    expect(participants.calls, 2);
  });

  testWidgets('상세 갱신은 변경된 정보를 표시하고 권한을 잃으면 이전 내용도 즉시 숨긴다', (tester) async {
    final concerts = _ControlledConcertRepository();
    await _pump(tester, concerts: concerts);
    final container = _container(tester);
    final latest = FakeConcertRepository.sample.copyWith(
      title: '수정한 공연',
      version: FakeConcertRepository.sample.version + 1,
    );
    concerts.respond = () async => latest;
    container.invalidate(concertDetailProvider(12));
    await tester.pump();
    await tester.pump();
    expect(
      tester.widget<ConcertInfoTab>(find.byType(ConcertInfoTab)).detail,
      latest,
    );
    concerts.respond = () async => latest.copyWith(myBandIds: []);
    container.invalidate(concertDetailProvider(12));
    await tester.pump();
    await tester.pump();
    expect(find.byType(ConcertInfoTab), findsNothing);
    expect(find.byType(ConcertPageHeader), findsNothing);
    expect(find.byKey(ConcertDetailView.forbiddenKey), findsOneWidget);
  });

  testWidgets('공연 정보 탭에서 팀 셋리스트를 열고 복귀하면 참여 밴드를 갱신한다', (tester) async {
    var opened = 0;
    final participants = _ControlledParticipantsRepository();
    await _pump(
      tester,
      participants: participants,
      onBandTap: (bandId) async {
        expect(bandId, FakeConcertParticipantsRepository.sample.first.bandId);
        opened++;
      },
    );
    expect(participants.calls, 1);

    final lineupButton = find.byType(ShowTeamAvatar).first;
    await tester.dragUntilVisible(
      lineupButton.hitTestable(),
      find.byType(CustomScrollView),
      const Offset(0, -250),
    );
    await tester.tap(lineupButton);
    expect(opened, 1);
    await tester.pump();
    expect(participants.calls, 2);

    await _pump(
      tester,
      concerts: FakeConcertRepository(forbiddenConcertIds: {12}),
      onBandTap: (_) async {
        opened++;
      },
    );
    expect(find.byType(ShowTeamAvatar), findsNothing);
  });

  testWidgets('불러오는 동안은 상단 바와 진행 표시만 보인다', (tester) async {
    final repository = _PendingConcertRepository();
    await _pump(tester, concerts: repository);

    expect(find.byType(AppTopBar), findsOneWidget);
    expect(find.byType(LoadingView), findsOneWidget);
    expect(find.byType(AppSkeleton), findsOneWidget);
    expect(find.byType(ConcertPageHeader), findsNothing);

    repository.response.complete(FakeConcertRepository.sample);
    await tester.pump();
    expect(find.byType(ConcertPageHeader), findsOneWidget);
    expect(find.byType(AppSkeleton), findsNothing);
  });

  testWidgets('팀 셋리스트 연타는 한 번만 열고 다른 라우트 위에서 늦게 복귀해도 갱신하지 않는다', (tester) async {
    final returned = Completer<void>();
    final participants = _ControlledParticipantsRepository();
    var opened = 0;
    await _pump(
      tester,
      participants: participants,
      onBandTap: (_) {
        opened++;
        return returned.future;
      },
    );
    final info = tester.widget<ConcertInfoTab>(find.byType(ConcertInfoTab));
    info.onBandTap!(3);
    info.onBandTap!(3);
    expect(opened, 1);
    final context = tester.element(find.byType(ConcertDetailView));
    final route = Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => const Scaffold()));
    await tester.pumpAndSettle();
    returned.complete();
    await tester.pump();
    expect(participants.calls, 1);
    Navigator.of(context).pop();
    await route;
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(participants.calls, 1);
  });

  testWidgets('이전 공연 상세에서 잡은 팀 콜백은 상세가 교체되면 이동하지 않는다', (tester) async {
    final concerts = _ControlledConcertRepository();
    var opened = 0;
    await _pump(tester, concerts: concerts, onBandTap: (_) async => opened++);
    final old = tester.widget<ConcertInfoTab>(find.byType(ConcertInfoTab));
    concerts.respond = () async => FakeConcertRepository.sample.copyWith(
      version: FakeConcertRepository.sample.version + 1,
    );
    _container(tester).invalidate(concertDetailProvider(12));
    await tester.pump();
    await tester.pump();
    old.onBandTap!(3);
    await tester.pump();
    expect(opened, 0);
    final current = tester.widget<ConcertInfoTab>(find.byType(ConcertInfoTab));
    current.onBandTap!(3);
    await tester.pump();
    expect(opened, 1);
  });

  testWidgets('이전 저장소에서 시작한 셋리스트 결과는 새 소유자의 참여자 목록을 무효화하지 않는다', (tester) async {
    final returned = Completer<void>();
    await _pump(tester, onBandTap: (_) => returned.future);
    final container = _container(tester);
    final originalState = tester.state(find.byType(ConcertDetailView));
    tester.widget<ConcertInfoTab>(find.byType(ConcertInfoTab)).onBandTap!(3);

    final nextParticipants = _ControlledParticipantsRepository()
      ..respond = () async => [
        FakeConcertParticipantsRepository.sample.first.copyWith(
          name: 'next owner band',
        ),
      ];
    container.updateOverrides([
      concertManagementRepositoryProvider.overrideWith(
        (ref) => FakeConcertManagementRepository(
          ref.watch(concertRepositoryProvider),
          ref.watch(concertParticipantsRepositoryProvider),
        ),
      ),
      concertRepositoryProvider.overrideWithValue(
        _ControlledConcertRepository(),
      ),
      concertParticipantsRepositoryProvider.overrideWithValue(nextParticipants),
    ]);
    await tester.pump();
    await tester.pump();
    expect(tester.state(find.byType(ConcertDetailView)), same(originalState));
    expect(
      container
          .read(concertParticipantsProvider(12))
          .requireValue
          .teams
          .map((team) => team.name),
      ['next owner band'],
    );
    final requestsBeforeReturn = nextParticipants.calls;
    returned.complete();
    await tester.pump();
    await tester.pump();
    expect(nextParticipants.calls, requestsBeforeReturn);
    expect(
      tester.widget<ShowTeamAvatar>(find.byType(ShowTeamAvatar).first).name,
      'next owner band',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('폐기된 공연 화면의 셋리스트 결과는 새 화면의 참여자 목록을 무효화하지 않는다', (tester) async {
    final returned = Completer<void>();
    await _pump(tester, onBandTap: (_) => returned.future);
    tester.widget<ConcertInfoTab>(find.byType(ConcertInfoTab)).onBandTap!(3);
    final nextParticipants = _ControlledParticipantsRepository();
    await _pump(tester, participants: nextParticipants);
    expect(nextParticipants.calls, 1);
    returned.complete();
    await tester.pump();
    await tester.pump();
    expect(nextParticipants.calls, 1);
    expect(find.byType(ConcertInfoTab), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final change in [
    'archived',
    'removed-band',
    'membership-lost',
    'roster-forbidden',
    'roster-not-found',
    'tab-left',
  ]) {
    testWidgets('셋리스트 복귀는 현재 접근 가능한 정보만 갱신한다 ($change)', (tester) async {
      final returned = Completer<void>();
      final concerts = _ControlledConcertRepository();
      final participants = _ControlledParticipantsRepository();
      await _pump(
        tester,
        concerts: concerts,
        participants: participants,
        onBandTap: (_) => returned.future,
      );
      final container = _container(tester);
      tester.widget<ConcertInfoTab>(find.byType(ConcertInfoTab)).onBandTap!(
        9001,
      );
      if (change == 'tab-left') {
        await tester.tap(_tab(ConcertPageTab.feed));
        await tester.pump();
      } else {
        concerts.respond = () async => FakeConcertRepository.sample.copyWith(
          status: change == 'archived'
              ? ConcertStatus.ended
              : ConcertStatus.recruiting,
          myBandIds: change == 'membership-lost' ? [] : [3],
        );
        await container.refresh(concertDetailProvider(12).future);
        participants.respond = () async => switch (change) {
          'roster-forbidden' => throw const ApiException(
            statusCode: 403,
            code: 'AUTH_005',
          ),
          'roster-not-found' => throw const ApiException(
            statusCode: 404,
            code: 'CONCERT_001',
          ),
          'removed-band' => [FakeConcertParticipantsRepository.sample.first],
          _ => FakeConcertParticipantsRepository.sample,
        };
        await AsyncValue.guard(
          () => container.refresh(concertParticipantsProvider(12).future),
        );
        await tester.pump();
      }
      final beforeReturn = participants.calls;
      returned.complete();
      await tester.pump();
      await tester.pump();
      final accessible = change == 'archived' || change == 'removed-band';
      expect(participants.calls, beforeReturn + (accessible ? 1 : 0));
      if (change == 'archived') {
        expect(
          tester
              .widget<ConcertParticipantsPreview>(
                find.byType(ConcertParticipantsPreview),
              )
              .readOnly,
          isTrue,
        );
        expect(
          find.byKey(const ValueKey('concert_participantsEdit')),
          findsNothing,
        );
      } else if (change == 'removed-band') {
        expect(
          tester
              .widgetList<ShowTeamAvatar>(find.byType(ShowTeamAvatar))
              .where((avatar) => !avatar.recruiting)
              .map((avatar) => avatar.name),
          [FakeConcertParticipantsRepository.sample.first.name],
        );
      } else if (change == 'membership-lost' || change == 'roster-forbidden') {
        expect(find.byKey(ConcertDetailView.forbiddenKey), findsOneWidget);
      } else if (change == 'roster-not-found') {
        expect(find.byKey(ConcertDetailView.notFoundKey), findsOneWidget);
      } else {
        expect(find.byType(ConcertInfoTab), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('참여 팀 멤버가 아니면(403) 내용 없이 안내하고 이전 화면으로 돌아가게 한다', (tester) async {
    var backs = 0;
    await _pump(
      tester,
      concerts: FakeConcertRepository(forbiddenConcertIds: {12}),
      onBack: () => backs++,
    );

    expect(find.byKey(ConcertDetailView.forbiddenKey), findsOneWidget);
    expect(find.byType(ConcertPageHeader), findsNothing);

    await tester.tap(_actionOf(ConcertDetailView.forbiddenKey));
    expect(backs, 1);
  });

  testWidgets('응답의 내 밴드가 비어 있으면 참여자가 아닌 것으로 본다', (tester) async {
    await _pump(
      tester,
      concerts: FakeConcertRepository(
        concerts: [FakeConcertRepository.sample.copyWith(myBandIds: [])],
      ),
    );

    expect(find.byKey(ConcertDetailView.forbiddenKey), findsOneWidget);
    expect(find.byType(ConcertInfoTab), findsNothing);
  });

  testWidgets('없는 공연(404)은 안내하고 이전 화면으로 돌아가게 한다', (tester) async {
    var backs = 0;
    await _pump(tester, concertId: 99, onBack: () => backs++);

    expect(find.byKey(ConcertDetailView.notFoundKey), findsOneWidget);
    expect(find.byType(ConcertPageHeader), findsNothing);

    await tester.tap(_actionOf(ConcertDetailView.notFoundKey));
    expect(backs, 1);
  });

  testWidgets('다시 시도는 즉시 요청하고 응답 전 중복 탭은 새 요청을 보내지 않는다', (tester) async {
    final repository = _ControlledConcertRepository()
      ..respond = () => Future.error(const NetworkException());
    await _pump(tester, concerts: repository);
    expect(find.byKey(ConcertDetailView.failureKey), findsOneWidget);
    final response = Completer<ConcertDetail>();
    repository.respond = () => response.future;

    await tester.tap(_actionOf(ConcertDetailView.failureKey));
    await tester.pump();
    expect(repository.calls, 2);
    expect(
      tester.widget<AppButton>(_actionOf(ConcertDetailView.failureKey)).loading,
      isTrue,
    );
    await tester.tap(_actionOf(ConcertDetailView.failureKey));
    await tester.pump();
    expect(repository.calls, 2);

    response.complete(FakeConcertRepository.sample);
    await tester.pump();
    expect(find.byKey(ConcertDetailView.failureKey), findsNothing);
    expect(find.byType(ConcertPageHeader), findsOneWidget);
    expect(repository.calls, 2);
  });

  testWidgets('상세 갱신이 실패하면 옛 내용 대신 실패와 다시 시도를 보인다', (tester) async {
    final repository = _ControlledConcertRepository();
    await _pump(tester, concerts: repository);
    expect(find.byType(ConcertPageHeader), findsOneWidget);

    repository.respond = () => Future.error(const NetworkException());
    _container(tester).invalidate(concertDetailProvider(12));
    await tester.pump();
    await tester.pump();

    expect(find.byType(ConcertPageHeader), findsNothing);
    expect(find.byKey(ConcertDetailView.failureKey), findsOneWidget);
    repository.respond = () async => FakeConcertRepository.sample;
    await tester.tap(_actionOf(ConcertDetailView.failureKey));
    await tester.pump();
    await tester.pump();
    expect(find.byType(ConcertPageHeader), findsOneWidget);
  });

  testWidgets('참여 밴드 갱신에서 권한 철회·삭제를 알리면 이전 내용도 숨긴다', (tester) async {
    for (final (error, key) in [
      (
        const ApiException(statusCode: 403, code: 'AUTH_005'),
        ConcertDetailView.forbiddenKey,
      ),
      (
        const ApiException(statusCode: 404, code: 'CONCERT_001'),
        ConcertDetailView.notFoundKey,
      ),
    ]) {
      final repository = _ControlledParticipantsRepository();
      await _pump(tester, participants: repository);
      expect(
        tester
            .widgetList<ShowTeamAvatar>(find.byType(ShowTeamAvatar))
            .where((avatar) => !avatar.recruiting)
            .length,
        2,
      );

      repository.respond = () => Future.error(error);
      _container(tester).invalidate(concertParticipantsProvider(12));
      await tester.pump();
      await tester.pump();

      expect(find.byKey(key), findsOneWidget);
      expect(find.byType(ConcertPageHeader), findsNothing);
      expect(find.byType(ShowTeamAvatar), findsNothing);
    }
  });

  testWidgets('다른 403·404와 코드가 어긋난 오류는 접근 차단 대신 다시 시도를 보인다', (tester) async {
    for (final error in [
      const ApiException(statusCode: 403, code: 'OTHER'),
      const ApiException(statusCode: 404),
      const ApiException(statusCode: 500, code: 'CONCERT_001'),
    ]) {
      await _pump(
        tester,
        concerts: _ControlledConcertRepository()
          ..respond = () => Future.error(error),
      );

      expect(find.byKey(ConcertDetailView.failureKey), findsOneWidget);
      expect(find.byKey(ConcertDetailView.forbiddenKey), findsNothing);
      expect(find.byKey(ConcertDetailView.notFoundKey), findsNothing);
    }
  });

  testWidgets('참여 밴드 재시도 중 탭을 왕복해도 중복 요청을 보내지 않는다', (tester) async {
    final repository = _ControlledParticipantsRepository()
      ..respond = () => Future.error(const NetworkException());
    await _pump(tester, participants: repository);
    final retry = find.descendant(
      of: find.byType(ConcertParticipantsPreview),
      matching: find.byType(AppButton),
    );
    final response = Completer<List<ConcertParticipant>>();
    repository.respond = () => response.future;
    Future<void> tapVisible(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target);
      await tester.pump();
    }

    await tapVisible(retry);
    expect(repository.calls, 2);

    // 아래쪽 오류 버튼으로 스크롤하면 위쪽 sliver는 캐시 밖으로 빠질 수 있다.
    // 위치를 먼저 복원하고 프레임을 그린 뒤 탭의 실제 hit target을 찾는다.
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pump();
    await tapVisible(_tab(ConcertPageTab.feed));
    await tapVisible(_tab(ConcertPageTab.info));

    expect(tester.widget<AppButton>(retry).loading, isTrue);
    await tapVisible(retry);
    expect(repository.calls, 2);
    response.complete(FakeConcertParticipantsRepository.sample);
    await tester.pump();
    expect(
      tester
          .widgetList<ShowTeamAvatar>(find.byType(ShowTeamAvatar))
          .where((avatar) => !avatar.recruiting)
          .length,
      2,
    );
  });

  testWidgets('탭을 누르면 같은 화면에서 정보·피드·일정 내용이 바뀐다', (tester) async {
    await _pump(tester);

    for (final tab in [ConcertPageTab.feed, ConcertPageTab.schedule]) {
      await tester.tap(_tab(tab));
      await tester.pump();

      expect(
        tester.widget<AppTabList>(find.byType(AppTabList)).selectedIndex,
        tab.index,
      );
      expect(find.byType(ConcertInfoTab), findsNothing, reason: '$tab');
      expect(find.byType(EmptyView), findsOneWidget, reason: '$tab');
    }

    await tester.tap(_tab(ConcertPageTab.info));
    await tester.pump();
    expect(find.byType(ConcertInfoTab), findsOneWidget);
  });

  testWidgets('피드 탭은 피드 기능이 준 내용을 보이고, 그 탭에서만 글쓰기 버튼이 보인다', (tester) async {
    var writes = 0;
    await _pump(
      tester,
      feedTabBuilder: (concert) =>
          SliverToBoxAdapter(child: Text('피드 ${concert.concertId}')),
      onWriteFeedPost: () => writes++,
    );
    expect(find.byKey(ConcertDetailView.writeFeedPostKey), findsNothing);

    await tester.tap(_tab(ConcertPageTab.feed));
    // 플로팅 버튼이 커지며 나타나는 시간.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('피드 12'), findsOneWidget);
    await tester.tap(find.byKey(ConcertDetailView.writeFeedPostKey));
    expect(writes, 1);

    await tester.tap(_tab(ConcertPageTab.schedule));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(ConcertDetailView.writeFeedPostKey), findsNothing);
  });

  testWidgets('정보 수정을 누르면 onEdit을 부른다', (tester) async {
    var edits = 0;
    await _pump(tester, onEdit: () => edits++);

    await tester.tap(
      find.descendant(
        of: find.byType(ConcertPageHeader),
        matching: find.byType(AppButton),
      ),
    );

    expect(edits, 1);
  });

  testWidgets('폭 320의 작은 화면에서도 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pump(tester);

    expect(tester.takeException(), isNull);
  });
}
