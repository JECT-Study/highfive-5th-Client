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
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/models/concert_participant.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/models/recruitment_status.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_participants_preview.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_section.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_tag.dart';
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
  ValueChanged<int>? onBandTap,
  ConcertDetail detail = FakeConcertRepository.sample,
  bool readOnly = false,
  VoidCallback? onStartRecruitPost,
  VoidCallback? onOpenReceivedInquiries,
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        concertRepositoryProvider.overrideWithValue(
          FakeConcertRepository(concerts: [detail]),
        ),
        concertManagementRepositoryProvider.overrideWith(
          (ref) => FakeConcertManagementRepository(
            ref.watch(concertRepositoryProvider),
            ref.watch(concertParticipantsRepositoryProvider),
          ),
        ),
        concertParticipantsRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ConcertParticipantsPreview(
              concertId: 12,
              recruitTeamCount: recruitTeamCount,
              onBandTap: onBandTap,
              readOnly: readOnly,
              onStartRecruitPost: onStartRecruitPost,
              onOpenReceivedInquiries: onOpenReceivedInquiries,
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

  testWidgets('카드 탭은 명단을 다시 읽지 않고 빈 셋리스트를 포함한 선택한 팀만 연다', (tester) async {
    final teams = [
      for (final id in [3, 7, 9])
        ConcertParticipant(
          bandId: id,
          name: '밴드 $id',
          isHost: id == 3,
          setlistTotalCount: id == 9 ? 0 : 2,
        ),
    ];
    final repository = _ControlledParticipantsRepository()
      ..respond = (() async => teams);
    final requested = <int>[];
    await _pump(tester, repository, onBandTap: requested.add);
    Finder card(int id) => find.byWidgetPredicate(
      (w) => w is ShowLineupItem && w.name == '밴드 $id',
    );
    Future<void> tapCard(int id) async {
      await tester.ensureVisible(card(id));
      await tester.tap(card(id));
      await tester.pump();
    }

    expect(requested, isEmpty);
    expect(tester.widget<ShowLineupItem>(card(9)).onTap, isNotNull);
    await tapCard(3);
    expect(requested, [3]);
    await tapCard(7);
    expect(requested, [3, 7]);
    expect(repository.calls, 1);
    await tapCard(7);
    expect(requested, [3, 7, 7]);
    expect(repository.calls, 1);
    await tapCard(9);
    expect(requested, [3, 7, 7, 9]);
    expect(repository.calls, 1);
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

  testWidgets('편집 중에는 주최·참여 팀 탭이 이동하지 않고 편집을 닫으면 다시 연다', (tester) async {
    final opened = <int>[];
    final repository = _ControlledParticipantsRepository()
      ..respond = () async => [
        for (final team in FakeConcertParticipantsRepository.sample)
          team.copyWith(setlistTotalCount: 0),
      ];
    await _pump(
      tester,
      repository,
      detail: FakeConcertRepository.sample.copyWith(
        myPermissions: const ConcertPermissions(
          isHostLeader: true,
          isTeamLeader: true,
        ),
      ),
      onBandTap: opened.add,
    );
    final oldCardTap = tester
        .widget<ShowLineupItem>(find.byType(ShowLineupItem).first)
        .onTap!;
    final edit = find.byKey(const ValueKey('concert_participantsEdit'));
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pump();
    oldCardTap();
    for (final avatar in find.byType(ShowTeamAvatar).evaluate().toList()) {
      final ink = find.ancestor(
        of: find.byWidget(avatar.widget),
        matching: find.byType(InkWell),
      );
      expect(tester.widget<InkWell>(ink).onTap, isNull);
    }
    expect(
      tester
          .widgetList<ShowLineupItem>(find.byType(ShowLineupItem))
          .map((card) => card.onTap),
      everyElement(isNull),
    );
    expect(opened, isEmpty);
    expect(find.byKey(const ValueKey('concert_remove_3')), findsNothing);
    expect(find.byKey(const ValueKey('concert_remove_9001')), findsOneWidget);
    await tester.tap(edit);
    await tester.pump();
    final card = find.byType(ShowLineupItem).last;
    await tester.ensureVisible(card);
    await tester.tap(card);
    expect(opened, [9001]);
  });

  testWidgets('이전 명단에서 보관한 팀 콜백은 명단 교체 뒤 이동하지 않는다', (tester) async {
    final opened = <int>[];
    final repository = _ControlledParticipantsRepository()
      ..respond = () async => [
        for (final team in FakeConcertParticipantsRepository.sample)
          team.copyWith(setlistTotalCount: 0),
      ];
    await _pump(tester, repository, onBandTap: opened.add);
    final tap = tester
        .widget<ShowLineupItem>(find.byType(ShowLineupItem).last)
        .onTap!;
    final scope = ProviderScope.containerOf(
      tester.element(find.byType(ConcertParticipantsPreview)),
    );
    repository.respond = () async => [
      FakeConcertParticipantsRepository.sample.first,
    ];
    scope.invalidate(concertParticipantsProvider(12));
    await tester.pump();
    await tester.pump();
    tap();
    expect(opened, isEmpty);
    expect(tester.takeException(), isNull);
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

  testWidgets('편집은 주최 대표자에게만 시안의 네모 태그로 보이고 누르는 영역은 44 이상이다', (tester) async {
    await _pump(
      tester,
      _ControlledParticipantsRepository(),
      detail: FakeConcertRepository.sample.copyWith(myPermissions: _hostLeader),
    );
    await tester.pump();

    final edit = find.byKey(const ValueKey('concert_participantsEdit'));
    final target = tester.getRect(edit);
    final chip = tester.getRect(
      find.descendant(of: edit, matching: find.byType(AppTag)),
    );
    expect(target.width, greaterThanOrEqualTo(44));
    expect(target.height, greaterThanOrEqualTo(44));
    // Figma 2217:123306 TagSquare: 글자 줄 + 위아래 5 = 27, 헤더 줄 오른쪽 끝.
    expect(chip.height, closeTo(27, 0.5));
    expect(chip.right, target.right);
    expect(chip.center.dy, target.center.dy);
    // 44 영역이 늘린 높이는 위 여백과 제목 아래 간격에서 덜어 시안 자리를 지킨다:
    // 위 12 + 영역 44 + 8 = 아바타 64 (시안 63), 헤더 줄 가운데 34 (시안 33.5).
    final sectionTop = tester.getTopLeft(find.byType(ConcertSection).first).dy;
    final avatarTop = tester.getTopLeft(find.byType(ShowTeamAvatar).first).dy;
    expect(target.top - sectionTop, AppSpacing.x3);
    expect(target.center.dy - sectionTop, 34);
    expect(avatarTop - target.bottom, AppSpacing.x2);
    expect(avatarTop - sectionTop, 64);

    final semantics = tester.ensureSemantics();
    String label() => tester
        .widget<AppTag>(
          find.descendant(of: edit, matching: find.byType(AppTag)),
        )
        .label;
    Matcher toggled(bool on) =>
        isSemantics(isButton: true, hasToggledState: true, isToggled: on);
    final idleLabel = label();
    expect(tester.getSemantics(edit), toggled(false));

    // 칩 밖이라도 44 영역 안을 누르면 편집이 열리고, 주최 팀에는 빼기가 없다.
    await tester.tapAt(target.topLeft + const Offset(1, 1));
    await tester.pump();
    expect(find.byKey(const ValueKey('concert_remove_9001')), findsOneWidget);
    expect(find.byKey(const ValueKey('concert_remove_3')), findsNothing);
    // Figma 편집 시안: 빼기 원 16의 가운데는 아바타 오른쪽 끝 근처(44, 10)다.
    // 누르는 영역은 아바타 안에서 44 이상으로 둔다.
    final remove = find.byKey(const ValueKey('concert_remove_9001'));
    final guest = tester.getRect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ShowTeamAvatar &&
            widget.name == FakeConcertParticipantsRepository.sample.last.name,
      ),
    );
    final circle = tester.getRect(
      find.descendant(
        of: remove,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              (widget.decoration as BoxDecoration?)?.shape == BoxShape.circle,
        ),
      ),
    );
    final removeTarget = tester.getRect(remove);
    expect(circle.size, const Size.square(16));
    expect(circle.center - guest.topLeft, const Offset(44, 10));
    expect(removeTarget.width, greaterThanOrEqualTo(44));
    expect(removeTarget.height, greaterThanOrEqualTo(44));
    expect(guest.intersect(removeTarget), removeTarget);
    // 시안의 편집 중 화면도 같은 칩이다. 상태는 문구 대신 접근성 토글로 알리고 같은 칩으로 나간다.
    expect(label(), idleLabel);
    expect(tester.getSemantics(edit), toggled(true));
    await tester.tap(edit);
    await tester.pump();
    expect(find.byKey(const ValueKey('concert_remove_9001')), findsNothing);
    expect(tester.getSemantics(edit), toggled(false));
    semantics.dispose();

    await _pump(tester, _ControlledParticipantsRepository());
    await tester.pump();
    expect(edit, findsNothing);
  });

  testWidgets('공연 다크 팔레트에서는 시안의 배지·모집 중 색 역할을 쓰고 라이트는 기존 색을 둔다', (
    tester,
  ) async {
    final dark = AppTheme.concertDark.extension<AppColors>()!;
    for (final (theme, badge, recruitingName) in [
      (AppTheme.concertDark, dark.interactionInactive, dark.labelAssistive),
      (AppTheme.light, null, null),
    ]) {
      await _pump(
        tester,
        _ControlledParticipantsRepository(),
        recruitTeamCount: 3,
        theme: theme,
      );

      final avatars = tester
          .widgetList<ShowTeamAvatar>(find.byType(ShowTeamAvatar))
          .toList();
      expect(
        avatars.firstWhere((avatar) => avatar.hostLabel != null).hostBadgeColor,
        badge,
      );
      expect(
        avatars.firstWhere((avatar) => avatar.recruiting).recruitingNameColor,
        recruitingName,
      );
    }
  });

  group('팀 추가하기', () {
    final lineup = [
      for (final team in FakeConcertParticipantsRepository.sample)
        team.copyWith(setlistTotalCount: 1),
    ];
    _ControlledParticipantsRepository roster({int emptySlots = 1}) =>
        _ControlledParticipantsRepository()
          ..respond = (() async => lineup)
          ..emptySlotCount = emptySlots;
    final recruiting = FakeConcertRepository.sample.copyWith(
      myPermissions: _hostLeader,
    );
    final noPost = recruiting.copyWith(
      recruitment: null,
      status: ConcertStatus.preparing,
    );
    final add = find.byType(ShowLineupAddButton);
    final pending = find.byType(ShowLineupPlaceholder);

    testWidgets('공고가 없으면 공고 작성, 모집 중이면 받은 문의를 합류 대기 줄 아래에서 연다', (tester) async {
      var started = 0;
      var inquiries = 0;
      for (final (detail, expected) in [
        (noPost, (1, 0)),
        (recruiting, (1, 1)),
      ]) {
        await _pump(
          tester,
          roster(),
          detail: detail,
          onStartRecruitPost: () => started++,
          onOpenReceivedInquiries: () => inquiries++,
        );
        await tester.pump();

        expect(
          tester.getTopLeft(add).dy,
          greaterThan(tester.getBottomLeft(pending).dy),
        );
        await tester.ensureVisible(add);
        await tester.tap(add);
        expect((started, inquiries), expected);
      }
    });

    testWidgets('서버 빈 자리 수가 없는 응답은 모집 목표로 계산한 실제 빈 자리에서만 보인다', (tester) async {
      // 비주최 팀이 하나 합류했다. 목표 3이면 2자리가 남고, 목표 1이면 찼다.
      for (final (recruitTeamCount, expected) in [
        (3, findsOneWidget),
        (1, findsNothing),
      ]) {
        await _pump(
          tester,
          _ControlledParticipantsRepository()..respond = (() async => lineup),
          recruitTeamCount: recruitTeamCount,
          detail: noPost,
          onStartRecruitPost: () {},
        );
        await tester.pump();

        expect(add, expected, reason: '모집 목표 $recruitTeamCount');
      }
    });

    testWidgets('권한·빈 자리·진행 중 공연·열린 공고·연결된 경로 중 하나라도 없으면 숨긴다', (tester) async {
      final recruitment = recruiting.recruitment!;
      for (final (reason, detail, emptySlots, readOnly, start, open) in [
        (
          '일반 참여자',
          noPost.copyWith(
            myPermissions: FakeConcertRepository.sample.myPermissions,
          ),
          1,
          false,
          true,
          true,
        ),
        (
          '마감한 공고',
          recruiting.copyWith(
            recruitment: recruitment.copyWith(status: RecruitmentStatus.closed),
          ),
          1,
          false,
          true,
          true,
        ),
        (
          '알 수 없는 공고 상태',
          recruiting.copyWith(
            recruitment: recruitment.copyWith(
              status: RecruitmentStatus.unknown,
            ),
          ),
          1,
          false,
          true,
          true,
        ),
        (
          '종료된 공연',
          noPost.copyWith(status: ConcertStatus.ended),
          1,
          true,
          true,
          true,
        ),
        (
          '알 수 없는 공연 상태',
          noPost.copyWith(status: ConcertStatus.unknown),
          1,
          false,
          true,
          true,
        ),
        ('빈 자리 없음', noPost, 0, false, true, true),
        ('공고 작성 경로 없음', noPost, 1, false, false, true),
        ('받은 문의 경로 없음', recruiting, 1, false, true, false),
      ]) {
        await _pump(
          tester,
          roster(emptySlots: emptySlots),
          detail: detail,
          readOnly: readOnly,
          onStartRecruitPost: start ? () {} : null,
          onOpenReceivedInquiries: open ? () {} : null,
        );
        await tester.pump();

        expect(add, findsNothing, reason: reason);
        // 합류 대기 줄은 권한과 상관없이 실제 빈 자리가 있을 때만 보인다.
        expect(
          pending,
          emptySlots > 0 && !readOnly ? findsOneWidget : findsNothing,
          reason: reason,
        );
      }
    });
  });
}

const _hostLeader = ConcertPermissions(isHostLeader: true, isTeamLeader: true);
