import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/widgets/band_members_section.dart';
import 'package:highfive/features/bands/presentation/widgets/band_profile_sections.dart';
import 'package:highfive/features/performances/data/repositories/dev_mock_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:highfive/features/performances/presentation/views/concert_band_profile_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/empty_view.dart';
import 'package:highfive/shared/widgets/error_view.dart';

class _BandProfiles extends FakeBandProfileRepository {
  _BandProfiles({this.failFirst = false})
    : super(
        profiles: {
          for (final profile in FakeBandProfileRepository.devProfiles.values)
            profile.bandId: profile.copyWith(
              media: profile.isMyBand
                  ? const []
                  : const [BandMedia.video(url: 'https://example.org/live')],
              members: [
                profile.members.first.copyWith(nickname: '${profile.name} 대표'),
              ],
            ),
        },
      );

  final bool failFirst;
  final requestedBands = <int>[];

  @override
  Future<BandProfile?> fetchProfile(int bandId) {
    requestedBands.add(bandId);
    if (failFirst && requestedBands.length == 1) {
      return Future.error(StateError('상세 조회 실패'));
    }
    return super.fetchProfile(bandId);
  }
}

Future<GoRouter> _openParticipant(
  WidgetTester tester, {
  int bandId = 9001,
  bool mock = false,
  bool forbidden = false,
  _BandProfiles? profiles,
}) async {
  final concertId = mock ? DevMockConcertRepository.mockConcertId : 12;
  final router = GoRouter(
    initialLocation: AppRoutes.showBandOf('$concertId', '$bandId'),
    routes: [
      concertBandRoute(usesConcertMock: mock),
      GoRoute(path: AppRoutes.show, builder: (_, _) => const SizedBox()),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bandProfileRepositoryProvider.overrideWithValue(
          profiles ?? _BandProfiles(),
        ),
        concertRepositoryProvider.overrideWithValue(
          FakeConcertRepository(
            concerts: [
              FakeConcertRepository.sample.copyWith(concertId: concertId),
            ],
            forbiddenConcertIds: {if (forbidden) concertId},
          ),
        ),
        concertParticipantsRepositoryProvider.overrideWithValue(
          FakeConcertParticipantsRepository(
            participants: {concertId: FakeConcertParticipantsRepository.sample},
          ),
        ),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.appDefault,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  for (final team in FakeConcertParticipantsRepository.sample) {
    testWidgets('참여 팀 ${team.bandId}의 소개·미디어·팀원을 공연 안에서 바로 본다', (tester) async {
      final profiles = _BandProfiles();
      final router = await _openParticipant(
        tester,
        bandId: team.bandId,
        profiles: profiles,
      );
      expect(
        router.state.matchedLocation,
        AppRoutes.showBandOf('12', '${team.bandId}'),
      );
      expect(find.byType(ConcertBandProfileView), findsOneWidget);
      expect(profiles.requestedBands, [team.bandId]);
      expect(find.byType(BandIntroSection), findsOneWidget);
      expect(
        find.byType(BandMediaSection),
        team.isHost ? findsNothing : findsOneWidget,
      );
      expect(find.text('코드 공유하기'), findsNothing);
      final member = find.descendant(
        of: find.byType(BandMembersSection),
        matching: find.text('${team.name} 대표'),
      );
      expect(member, findsOneWidget);
      await tester.ensureVisible(member);
      await tester.pumpAndSettle();
      final viewport = find.ancestor(
        of: member,
        matching: find.byType(Scrollable),
      );
      expect(
        tester.getRect(viewport.first).contains(tester.getCenter(member)),
        isTrue,
      );

      if (team.isHost) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.byTooltip('닫기'));
      }
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, AppRoutes.showOf('12'));
    });
  }

  testWidgets('추가 상세만 실패한 경우 공연 정보를 유지하고 상세를 다시 읽는다', (tester) async {
    final profiles = _BandProfiles(failFirst: true);
    await _openParticipant(tester, profiles: profiles);
    expect(find.text(FakeConcertRepository.sample.title), findsOneWidget);
    final error = tester.widget<ErrorView>(find.byType(ErrorView));
    error.onAction();
    await tester.pumpAndSettle();
    expect(profiles.requestedBands, [9001, 9001]);
    expect(find.byType(BandMembersSection), findsOneWidget);
    expect(find.byType(ErrorView), findsNothing);
  });

  testWidgets('목업 공연에서는 실제 밴드 프로필을 열 수 없다', (tester) async {
    final profiles = _BandProfiles();
    await _openParticipant(tester, mock: true, profiles: profiles);
    expect(
      find.text(FakeConcertParticipantsRepository.sample.last.name),
      findsOneWidget,
    );
    expect(profiles.requestedBands, isEmpty);
    expect(find.byType(BandMembersSection), findsNothing);
  });

  testWidgets('공연에 없는 팀 주소에서는 멤버 명단을 열 수 없다', (tester) async {
    final profiles = _BandProfiles();
    await _openParticipant(tester, bandId: 404, profiles: profiles);
    expect(find.byType(EmptyView), findsOneWidget);
    expect(profiles.requestedBands, isEmpty);
    expect(find.byType(BandMembersSection), findsNothing);
  });

  testWidgets('공연 접근이 거부되면 멤버 명단을 열 수 없다', (tester) async {
    final profiles = _BandProfiles();
    await _openParticipant(tester, forbidden: true, profiles: profiles);
    expect(find.byType(ErrorView), findsOneWidget);
    expect(profiles.requestedBands, isEmpty);
    expect(find.byType(BandMembersSection), findsNothing);
  });
}
