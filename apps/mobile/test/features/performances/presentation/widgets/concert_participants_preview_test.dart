import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/performances/data/repositories/concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_management_providers.dart';
import 'package:highfive/features/performances/models/concert_participant.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_participants_preview.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/empty_view.dart';
import 'package:highfive/shared/widgets/error_view.dart';
import 'package:highfive/shared/widgets/loading_view.dart';
import 'package:highfive/shared/widgets/show/show_lineup_item.dart';
import 'package:highfive/shared/widgets/show/show_team_avatar.dart';

/// 응답 시점을 테스트가 정한다.
class _PendingParticipantsRepository implements ConcertParticipantsRepository {
  final response = Completer<List<ConcertParticipant>>();

  @override
  Future<ConcertRoster> fetchParticipants(int concertId) =>
      response.future.then(ConcertRoster.new);
}

class _ControlledParticipantsRepository
    implements ConcertParticipantsRepository {
  var calls = 0;
  int? emptySlotCount;
  Future<List<ConcertParticipant>> Function() respond = () async =>
      FakeConcertParticipantsRepository.sample;

  @override
  Future<ConcertRoster> fetchParticipants(int concertId) {
    calls++;
    return respond().then(
      (teams) => ConcertRoster(teams, emptySlotCount: emptySlotCount),
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  ConcertParticipantsRepository repository, {
  int? recruitTeamCount,
  Widget Function(int)? teamDurationBuilder,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        concertRepositoryProvider.overrideWithValue(FakeConcertRepository()),
        concertManagementRepositoryProvider.overrideWith(
          (ref) => FakeConcertManagementRepository(
            ref.watch(concertRepositoryProvider),
            ref.watch(concertParticipantsRepositoryProvider),
          ),
        ),
        concertParticipantsRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ConcertParticipantsPreview(
              concertId: 12,
              recruitTeamCount: recruitTeamCount,
              teamDurationBuilder: teamDurationBuilder,
            ),
          ),
        ),
      ),
    ),
  );
  // 저장소 응답(마이크로태스크)을 반영한다. 시간을 흘려 자동 재시도를 부르지 않는다.
  await tester.pump();
}

void main() {
  testWidgets('팀별 미리보기와 전체 곡 수는 받은 값만 표시하고 미상은 숨긴다', (tester) async {
    final repository = _ControlledParticipantsRepository()
      ..respond = () async => [
        const ConcertParticipant(
          bandId: 9,
          name: '나인',
          isHost: true,
          setlistPreview: ['하나', '둘', '셋'],
          setlistTotalCount: 5,
        ),
        const ConcertParticipant(
          bandId: 7,
          name: '세븐',
          isHost: false,
          setlistTotalCount: 0,
        ),
        const ConcertParticipant(bandId: 3, name: '쓰리', isHost: false),
      ];
    await _pump(tester, repository);

    final cards = tester
        .widgetList<ShowLineupItem>(find.byType(ShowLineupItem))
        .toList();
    expect(cards.map((card) => card.name), ['나인', '세븐']);
    expect(cards.first.setList, ['하나', '둘', '셋']);
    expect(cards.first.setListMoreLabel, '+2');
    expect(cards.first.details, contains('5곡'));
    expect(cards.last.details, contains('0곡'));
    expect(repository.calls, 1);
  });

  testWidgets('연주 시간을 펼친 한 팀만 조회하고 빈 셋리스트는 조회하지 않는다', (tester) async {
    final teams = [
      for (final id in [3, 7, 9])
        ConcertParticipant(
          bandId: id,
          name: '밴드 $id',
          isHost: id == 3,
          setlistTotalCount: id == 9 ? 0 : 2,
        ),
    ];
    final requested = <int>{};
    await _pump(
      tester,
      _ControlledParticipantsRepository()..respond = (() async => teams),
      teamDurationBuilder: (bandId) {
        requested.add(bandId);
        return Text('시간 $bandId', key: ValueKey('duration_$bandId'));
      },
    );
    Finder card(int id) => find.byWidgetPredicate(
      (w) => w is ShowLineupItem && w.name == '밴드 $id',
    );
    Future<void> tapCard(int id) async {
      await tester.ensureVisible(card(id));
      await tester.tap(card(id));
      await tester.pump();
    }

    expect(requested, isEmpty);
    expect(tester.widget<ShowLineupItem>(card(9)).onTap, isNull);
    await tapCard(3);
    expect(requested, {3});
    expect(find.byKey(const ValueKey('duration_3')), findsOneWidget);
    await tapCard(7);
    expect(requested, {3, 7});
    expect(find.byKey(const ValueKey('duration_3')), findsNothing);
    expect(find.byKey(const ValueKey('duration_7')), findsOneWidget);
    await tapCard(7);
    expect(find.byKey(const ValueKey('duration_7')), findsNothing);
  });

  testWidgets('참여 밴드를 공연 순서대로 보이고 주최 팀에만 주최 배지를 단다', (tester) async {
    await _pump(tester, FakeConcertParticipantsRepository());

    final avatars = tester
        .widgetList<ShowTeamAvatar>(find.byType(ShowTeamAvatar))
        .toList();
    expect(
      avatars.map((avatar) => avatar.name),
      FakeConcertParticipantsRepository.sample.map((team) => team.name),
    );
    expect(avatars.map((avatar) => avatar.hostLabel != null), [true, false]);
  });

  testWidgets('삭제된 밴드가 목록에서 빠져도 서버가 준 빈자리 수만 보인다', (tester) async {
    final repo = _ControlledParticipantsRepository()..emptySlotCount = 1;
    await _pump(tester, repo, recruitTeamCount: 8);
    final avatars = tester.widgetList<ShowTeamAvatar>(
      find.byType(ShowTeamAvatar),
    );
    expect(avatars.where((avatar) => avatar.recruiting), hasLength(1));
    expect(avatars.where((avatar) => !avatar.recruiting), hasLength(2));
  });

  testWidgets('불러오는 동안은 진행 표시만 보인다', (tester) async {
    final repository = _PendingParticipantsRepository();
    await _pump(tester, repository);

    expect(find.byType(LoadingView), findsOneWidget);
    expect(find.byType(ShowTeamAvatar), findsNothing);

    repository.response.complete(const []);
    await tester.pump();
  });

  testWidgets('참여 밴드가 없으면 빈 안내를 보인다', (tester) async {
    await _pump(
      tester,
      FakeConcertParticipantsRepository(participants: {12: const []}),
    );

    expect(find.byType(EmptyView), findsOneWidget);
    expect(find.byType(ShowTeamAvatar), findsNothing);
  });

  testWidgets('다시 시도는 즉시 요청하고 응답 전 중복 탭은 새 요청을 보내지 않는다', (tester) async {
    for (final error in [
      const NetworkException(),
      const ApiException(statusCode: 404),
    ]) {
      final repository = _ControlledParticipantsRepository()
        ..respond = () => Future.error(error);
      await _pump(tester, repository);
      expect(find.byType(ErrorView), findsOneWidget);
      final response = Completer<List<ConcertParticipant>>();
      repository.respond = () => response.future;

      await tester.tap(find.byType(AppButton));
      await tester.pump();
      expect(repository.calls, 2);
      expect(tester.widget<AppButton>(find.byType(AppButton)).loading, isTrue);
      await tester.tap(find.byType(AppButton));
      await tester.pump();
      expect(repository.calls, 2);

      response.complete(FakeConcertParticipantsRepository.sample);
      await tester.pump();
      expect(find.byType(ErrorView), findsNothing);
      expect(find.byType(ShowTeamAvatar), findsNWidgets(2));
    }
  });

  testWidgets('갱신이 실패하면 옛 이름 대신 오류와 다시 시도를 보인다', (tester) async {
    final repository = _ControlledParticipantsRepository();
    await _pump(tester, repository);
    expect(find.byType(ShowTeamAvatar), findsNWidgets(2));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ConcertParticipantsPreview)),
    );

    repository.respond = () => Future.error(const NetworkException());
    container.invalidate(concertParticipantsProvider(12));
    await tester.pump();
    await tester.pump();

    expect(find.byType(ShowTeamAvatar), findsNothing);
    expect(find.byType(ErrorView), findsOneWidget);
    repository.respond = () async => FakeConcertParticipantsRepository.sample;
    await tester.tap(find.byType(AppButton));
    await tester.pump();
    await tester.pump();
    expect(find.byType(ShowTeamAvatar), findsNWidgets(2));
  });
}
