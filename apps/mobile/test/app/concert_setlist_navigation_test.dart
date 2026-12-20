import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/di/locator.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/lineup/data/repositories/fake_lineup_repository.dart';
import 'package:highfive/features/lineup/data/repositories/lineup_repository.dart';
import 'package:highfive/features/lineup/presentation/views/lineup_view.dart';
import 'package:highfive/features/lineup/presentation/views/setlist_view.dart';
import 'package:highfive/features/lineup/presentation/widgets/setlist_band_card.dart';
import 'package:highfive/features/lineup/presentation/widgets/song_add_sheet.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/performances/data/repositories/concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/models/concert_participant.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_management_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:highfive/features/performances/presentation/views/concert_detail_view.dart';
import 'package:highfive/features/performances/presentation/views/concert_band_profile_view.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_delete_button.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/show/show_lineup_item.dart';
import 'package:highfive/shared/widgets/show/show_team_avatar.dart';

class _Session extends SessionViewModel {
  @override
  Future<Session?> build() async => const Session(accessToken: 'memory');
}

class _Concerts implements ConcertRepository {
  _Concerts(this.detail);
  ConcertDetail detail;

  @override
  Future<ConcertDetail> fetchDetail(int concertId) async => detail;
}

class _Participants implements ConcertParticipantsRepository {
  _Participants(this.lineup);
  final FakeLineupRepository lineup;
  var calls = 0;

  @override
  Future<ConcertRoster> fetchParticipants(int concertId) async {
    calls++;
    final value = await lineup.getLineup(concertId);
    return ConcertRoster([
      for (final team in value.teams)
        ConcertParticipant(
          bandId: team.band.bandId,
          isHost: team.isHost,
          name: 'team ${team.band.bandId}',
          setlistPreview: team.setlistPreview,
          setlistTotalCount: team.setlistTotalCount,
        ),
    ], emptySlotCount: value.emptySlotCount);
  }
}

Future<ProviderContainer> _start(
  WidgetTester tester, {
  required bool host,
  bool ended = false,
}) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final concerts = _Concerts(
    FakeConcertRepository.sample.copyWith(
      status: ended ? ConcertStatus.ended : ConcertStatus.recruiting,
      myPermissions: ConcertPermissions(isHostLeader: host, isTeamLeader: host),
    ),
  );
  final lineup = FakeLineupRepository(concertIds: [12]);
  final participants = _Participants(lineup);
  getIt.registerFactory<LineupRepository>(() => lineup);
  addTearDown(() => getIt.reset());
  final container = ProviderContainer(
    overrides: [
      appEnvProvider.overrideWithValue(
        const AppEnv(
          flavor: Flavor.prod,
          apiBaseUrl: 'https://example.invalid',
          kakaoNativeAppKey: '',
          googleIosClientId: '',
          googleServerClientId: '',
        ),
      ),
      sessionExpiryProvider.overrideWithValue(SessionExpiry()),
      sessionProvider.overrideWith(_Session.new),
      bandProfileRepositoryProvider.overrideWithValue(
        FakeBandProfileRepository(),
      ),
      concertRepositoryProvider.overrideWithValue(concerts),
      concertParticipantsRepositoryProvider.overrideWithValue(participants),
      concertManagementRepositoryProvider.overrideWithValue(
        FakeConcertManagementRepository(concerts, participants),
      ),
    ],
  );
  addTearDown(container.dispose);
  await container.read(sessionProvider.future);
  container.read(routerProvider).go(AppRoutes.showOf('12'));
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: Consumer(
        builder: (_, ref, _) => MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: ref.watch(routerProvider),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  testWidgets('실제 정보 라우트에는 라인업 보기와 공연 삭제 액션이 없다', (tester) async {
    await _start(tester, host: true);
    expect(find.byKey(const ValueKey('concertInfo_viewLineup')), findsNothing);
    expect(find.byType(ConcertDeleteButton), findsNothing);
    expect(find.byType(ShowLineupItem), findsNWidgets(3));
  });

  for (final host in [false, true]) {
    for (final avatar in [true, false]) {
      for (final bandId in [3, 7]) {
        testWidgets(
          '${host ? 'host' : 'member'} ${avatar ? 'avatar' : 'lineup'} '
          '$bandId opens exact setlist and returns to same info scroll',
          (tester) async {
            final container = await _start(tester, host: host);
            final router = container.read(routerProvider);
            final detail = tester.state(find.byType(ConcertDetailView));
            final target = avatar
                ? find.byWidgetPredicate(
                    (w) => w is ShowTeamAvatar && w.name == 'team $bandId',
                  )
                : find.byWidgetPredicate(
                    (w) => w is ShowLineupItem && w.name == 'team $bandId',
                  );
            await tester.ensureVisible(target);
            await tester.pumpAndSettle();
            final position = tester
                .state<ScrollableState>(find.byType(Scrollable).first)
                .position;
            final offset = position.pixels;
            await tester.tap(target);
            await tester.pumpAndSettle();
            expect(
              router.state.uri.path,
              AppRoutes.showSetlistOf('12', '$bandId'),
            );
            expect(find.byType(LineupView), findsNothing);
            final view = tester.widget<SetlistView>(find.byType(SetlistView));
            expect((view.concertId, view.bandId), (12, bandId));
            expect(
              router.state.uri.path,
              AppRoutes.showSetlistOf('12', '$bandId'),
            );
            await tester.tap(find.byKey(SetlistView.backKey));
            await tester.pumpAndSettle();
            expect(router.state.uri.path, AppRoutes.showOf('12'));
            expect(tester.state(find.byType(ConcertDetailView)), same(detail));
            expect(position.pixels, offset);
            expect(find.byType(ShowTeamAvatar), findsWidgets);
          },
        );
      }
    }
  }

  for (final refresh in ['none', 'detail', 'roster', 'both']) {
    testWidgets('저장한 셋리스트는 복귀한 정보 탭의 곡 요약에 반영된다 ($refresh)', (tester) async {
      final container = await _start(tester, host: false);
      final session = container.read(sessionProvider).value;
      final avatar = find.byWidgetPredicate(
        (w) => w is ShowTeamAvatar && w.name == 'team 3',
      );
      await tester.ensureVisible(avatar);
      await tester.pumpAndSettle();
      await tester.tap(avatar);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(SetlistView.emptyAddKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'new original');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(SongAddSheet.originalKey));
      await tester.pumpAndSettle();
      final add = find.byKey(const ValueKey('songManual_submit'));
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      if (refresh == 'detail' || refresh == 'both') {
        final concerts = container.read(concertRepositoryProvider) as _Concerts;
        concerts.detail = concerts.detail.copyWith(
          version: concerts.detail.version + 1,
          title: 'same owner refreshed',
        );
        await container.refresh(concertDetailProvider(12).future);
        await tester.pumpAndSettle();
      }
      if (refresh == 'roster' || refresh == 'both') {
        await container.refresh(concertParticipantsProvider(12).future);
        await tester.pumpAndSettle();
      }
      expect(container.read(sessionProvider).value, same(session));
      expect(
        container
            .read(concertParticipantsProvider(12))
            .requireValue
            .teams
            .first
            .setlistTotalCount,
        0,
      );
      await tester.tap(find.byKey(SetlistView.doneKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(SetlistView.backKey));
      await tester.pumpAndSettle();
      expect(
        container.read(routerProvider).state.uri.path,
        AppRoutes.showOf('12'),
      );
      final card = tester.widget<ShowLineupItem>(
        find.byWidgetPredicate(
          (w) => w is ShowLineupItem && w.name == 'team 3',
        ),
      );
      expect(card.setList, ['new original']);
      expect(card.details, contains('1곡'));
    });
  }

  testWidgets('셋리스트의 밴드 프로필을 닫으면 셋리스트를 거쳐 같은 정보로 돌아온다', (tester) async {
    final container = await _start(tester, host: false);
    final router = container.read(routerProvider);
    final avatar = find.byWidgetPredicate(
      (w) => w is ShowTeamAvatar && w.name == 'team 3',
    );
    await tester.ensureVisible(avatar);
    await tester.pumpAndSettle();
    await tester.tap(avatar);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SetlistBandCard.profileKey));
    await tester.pumpAndSettle();
    expect(find.byType(ConcertBandProfileView), findsOneWidget);
    expect(router.state.uri.path, AppRoutes.showBandOf('12', '3'));
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    expect(find.byType(SetlistView), findsOneWidget);
    await tester.tap(find.byKey(SetlistView.backKey));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.showOf('12'));
  });

  testWidgets('종료 공연의 실제 팀은 읽기 전용 셋리스트 기록으로 이동한다', (tester) async {
    await _start(tester, host: true, ended: true);
    final avatar = find.byWidgetPredicate(
      (w) => w is ShowTeamAvatar && w.name == 'team 3',
    );
    await tester.ensureVisible(avatar);
    await tester.pumpAndSettle();
    await tester.tap(avatar);
    await tester.pumpAndSettle();
    expect(
      tester.widget<SetlistView>(find.byType(SetlistView)).concertEnded,
      isTrue,
    );
    expect(find.byKey(SetlistView.emptyAddKey), findsNothing);
    expect(find.byKey(SetlistView.editKey), findsNothing);
  });

  testWidgets('뒤에 남은 정보 화면의 콜백은 다른 라우트 위에 셋리스트를 쌓지 않는다', (tester) async {
    final container = await _start(tester, host: false);
    final info = tester.widget<ConcertDetailView>(
      find.byType(ConcertDetailView),
    );
    final router = container.read(routerProvider);
    final pending = router.push<void>(AppRoutes.showLineupOf(12));
    await tester.pumpAndSettle();
    info.onBandTap!(3);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.showLineupOf(12));
    expect(find.byType(SetlistView), findsNothing);
    router.pop();
    await pending;
    await tester.pumpAndSettle();
  });
}
