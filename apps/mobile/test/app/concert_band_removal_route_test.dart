import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/app.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/models/concert_management_failure.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:highfive/features/performances/presentation/view_models/concert_management_view_model.dart';
import 'package:highfive/features/performances/presentation/views/concert_band_profile_view.dart';
import 'package:highfive/features/performances/presentation/views/concert_detail_view.dart';
import 'package:highfive/shared/theme/app_typography.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/empty_view.dart';
import 'package:highfive/shared/widgets/show/show_confirm_popup.dart';
import 'package:highfive/shared/widgets/show/show_meta_text.dart';
import 'package:highfive/shared/widgets/show/show_team_avatar.dart';

class _SignedIn extends SessionViewModel {
  @override
  Future<Session?> build() async => const Session(accessToken: 'fixture');
}

final _host = FakeConcertRepository.sample.copyWith(
  myPermissions: const ConcertPermissions(
    isHostLeader: true,
    isTeamLeader: true,
  ),
);
final _guest = FakeConcertParticipantsRepository.sample.singleWhere(
  (team) => team.bandId == 9001,
);
const _edit = ValueKey('concert_participantsEdit');
const _removeGuest = ValueKey('concert_remove_9001');

Future<GoRouter> _mount(WidgetTester tester, ConcertDetail detail) async {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = FakeConcertManagementRepository(
    FakeConcertRepository(concerts: [detail]),
    FakeConcertParticipantsRepository(),
  );
  addTearDown(store.endSession);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bandProfileRepositoryProvider.overrideWithValue(
          FakeBandProfileRepository(
            profiles: {
              for (final band in FakeBandProfileRepository.devProfiles.values)
                band.bandId: band.copyWith(concerts: [], media: []),
            },
          ),
        ),
        appEnvProvider.overrideWithValue(
          const AppEnv(
            flavor: Flavor.prod,
            apiBaseUrl: 'http://localhost',
            kakaoNativeAppKey: 'fixture',
            googleIosClientId: 'fixture',
            googleServerClientId: 'fixture',
          ),
        ),
        sessionProvider.overrideWith(_SignedIn.new),
        sessionConcertRepositoryProvider.overrideWithValue(store),
      ],
      child: const HighfiveApp(),
    ),
  );
  final root = ProviderScope.containerOf(
    tester.element(find.byType(HighfiveApp)),
  );
  await root.read(sessionProvider.future);
  final router = root.read(routerProvider);
  router.go(AppRoutes.showOf('12'));
  await tester.pumpAndSettle();
  return router;
}

Finder get _guestAvatar => find.byWidgetPredicate(
  (widget) =>
      widget is ShowTeamAvatar &&
      !widget.recruiting &&
      widget.name == _guest.name,
);

void main() {
  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    final font = FontLoader(AppFontFamily.pretendard);
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(
        rootBundle.load('assets/fonts/pretendard/Pretendard-$weight.otf'),
      );
    }
    await font.load();
  });

  testWidgets('주최자가 참여 밴드를 빼면 재조회 목록과 프로필 딥링크에서 사라진다', (tester) async {
    final router = await _mount(tester, _host);
    final scoped = ProviderScope.containerOf(
      tester.element(find.byType(ConcertDetailView)),
    );
    final before = await scoped.read(concertParticipantsProvider(12).future);
    expect(before.teams.map((team) => team.bandId), [3, 9001]);

    await tester.ensureVisible(_guestAvatar);
    await tester.pump();
    router.push<void>(AppRoutes.showBandOf('12', '9001'));
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, AppRoutes.showBandOf('12', '9001'));
    expect(find.byType(ConcertBandProfileView), findsOneWidget);
    expect(find.text(_guest.name), findsOneWidget);
    expect(find.byType(ShowMetaText), findsWidgets);
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(_edit));
    await tester.pump();
    await tester.tap(find.byKey(_edit));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('concert_remove_3')), findsNothing);
    await tester.ensureVisible(find.byKey(_removeGuest));
    await tester.pump();
    await tester.tap(find.byKey(_removeGuest));
    await tester.pumpAndSettle();
    final confirm = find.descendant(
      of: find.byType(ShowConfirmPopup),
      matching: find.byType(AppButton),
    );
    await tester.tap(confirm.at(1));
    await tester.pumpAndSettle();

    final after = await scoped.read(concertParticipantsProvider(12).future);
    expect(after.teams.map((team) => team.bandId), [3]);
    expect(_guestAvatar, findsNothing);
    expect(find.byKey(_removeGuest), findsNothing);
    expect(find.byType(ShowConfirmPopup), findsNothing);
    router.go(AppRoutes.showBandOf('12', '9001'));
    await tester.pumpAndSettle();
    expect(find.byType(ConcertBandProfileView), findsOneWidget);
    expect(find.byType(EmptyView), findsOneWidget);
    expect(find.text(_guest.name), findsNothing);
    expect(find.byType(ShowMetaText), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('비주최자는 프로필을 열 수 있지만 참여 밴드 제거 UI와 명령은 차단된다', (tester) async {
    final router = await _mount(
      tester,
      _host.copyWith(
        myBandIds: const [9001],
        myPermissions: const ConcertPermissions(
          isHostLeader: false,
          isTeamLeader: true,
        ),
      ),
    );
    final scoped = ProviderScope.containerOf(
      tester.element(find.byType(ConcertDetailView)),
    );
    expect(find.byKey(_edit), findsNothing);
    expect(find.byKey(_removeGuest), findsNothing);
    await scoped
        .read(concertManagementViewModelProvider(12).notifier)
        .removeBand(9001);
    await tester.pumpAndSettle();
    expect(
      scoped.read(concertManagementViewModelProvider(12)).failure,
      ConcertManagementFailure.forbidden,
    );
    final roster = await scoped.read(concertParticipantsProvider(12).future);
    expect(roster.teams.map((team) => team.bandId), [3, 9001]);
    await tester.ensureVisible(_guestAvatar);
    await tester.pump();
    router.push<void>(AppRoutes.showBandOf('12', '9001'));
    await tester.pumpAndSettle();
    expect(find.byType(ConcertBandProfileView), findsOneWidget);
    expect(find.text(_guest.name), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
