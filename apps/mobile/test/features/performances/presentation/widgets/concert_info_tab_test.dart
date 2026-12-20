import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_management_providers.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/models/recruitment_status.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_info_tab.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_delete_button.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_participants_preview.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_section.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_venue_map.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/theme/app_typography.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/show/show_header.dart';
import 'package:highfive/shared/widgets/show/show_progress_card.dart';
import 'package:highfive/shared/widgets/show/show_team_avatar.dart';

Future<void> _pump(
  WidgetTester tester,
  ConcertDetail detail, {
  VoidCallback? onStartRecruitPost,
  VoidCallback? onManageRecruitPost,
  VoidCallback? onViewRecruitPost,
  Widget? ticketOverview,
  ValueChanged<int>? onBandTap,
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
        concertParticipantsRepositoryProvider.overrideWithValue(
          FakeConcertParticipantsRepository(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ConcertInfoTab(
              detail: detail,
              ticketOverview: ticketOverview,
              nativeAppKey: 'test',
              onBandTap: onBandTap,
              onStartRecruitPost: onStartRecruitPost,
              onManageRecruitPost: onManageRecruitPost,
              onViewRecruitPost: onViewRecruitPost,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

List<ShowHeaderInfoRow> _rows(WidgetTester tester) => tester
    .widgetList<ShowHeaderInfoRow>(find.byType(ShowHeaderInfoRow))
    .toList();

void main() {
  for (final host in [false, true]) {
    for (final status in [
      ConcertStatus.preparing,
      ConcertStatus.recruiting,
      ConcertStatus.ended,
    ]) {
      testWidgets('정보 탭은 $host·$status에서 팀 셋리스트를 열고 허용된 편집만 제공한다', (
        tester,
      ) async {
        final opened = <int>[];
        await _pump(
          tester,
          FakeConcertRepository.sample.copyWith(
            status: status,
            myPermissions: ConcertPermissions(
              isHostLeader: host,
              isTeamLeader: host,
            ),
          ),
          onBandTap: opened.add,
        );
        expect(
          find.byKey(const ValueKey('concertInfo_viewLineup')),
          findsNothing,
        );
        expect(find.byType(ConcertDeleteButton), findsNothing);
        expect(find.byType(ConcertParticipantsPreview), findsOneWidget);
        final participants = tester.widget<ConcertParticipantsPreview>(
          find.byType(ConcertParticipantsPreview),
        );
        expect(participants.readOnly, status == ConcertStatus.ended);
        final edit = find.byKey(const ValueKey('concert_participantsEdit'));
        final editable = host && status != ConcertStatus.ended;
        expect(edit, editable ? findsOneWidget : findsNothing);
        final avatar = find.byType(ShowTeamAvatar).first;
        await tester.ensureVisible(avatar);
        await tester.pumpAndSettle();
        await tester.tap(avatar);
        expect(opened, [3]);
        if (editable) {
          await tester.ensureVisible(edit);
          await tester.pumpAndSettle();
          await tester.tap(edit);
          await tester.pump();
          await tester.tap(avatar);
          expect(opened, [3], reason: '편집 중 팀 탭은 이동하지 않는다');
          expect(find.byKey(const ValueKey('concert_remove_3')), findsNothing);
          expect(
            find.byKey(const ValueKey('concert_remove_9001')),
            findsOneWidget,
          );
        }
      });
    }
  }

  testWidgets('판매 카드가 있을 때만 정보 구역을 나누고 작은 제목을 쓴다', (tester) async {
    final detail = FakeConcertRepository.sample.copyWith(
      status: ConcertStatus.selling,
      recruitment: null,
    );
    const overview = SizedBox(height: 180, key: ValueKey('ticketOverview'));
    final divider = find.byKey(const ValueKey('concertInfo_ticketDivider'));
    final title = find
        .descendant(
          of: find.byType(ConcertSection).first,
          matching: find.byType(Text),
        )
        .first;
    await _pump(tester, detail, ticketOverview: overview);
    expect(
      tester.getTopLeft(divider).dy,
      tester.getBottomLeft(find.byWidget(overview)).dy,
    );
    expect(tester.widget<Text>(title).style?.fontSize, AppFontSize.body1);
    await _pump(tester, detail);
    expect(divider, findsNothing);
    expect(tester.widget<Text>(title).style?.fontSize, AppFontSize.title1);
  });

  testWidgets('종료된 공연에는 모집·수정 대신 실제 참여 팀 수와 읽기 전용 기록을 보인다', (tester) async {
    final sample = FakeConcertRepository.sample;
    await _pump(
      tester,
      sample.copyWith(
        status: ConcertStatus.ended,
        myPermissions: const ConcertPermissions(
          isHostLeader: true,
          isTeamLeader: true,
        ),
      ),
      onStartRecruitPost: () {},
      onManageRecruitPost: () {},
    );
    final card = find.byKey(const ValueKey('concertInfo_ended'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.textContaining('2팀 참여')),
      findsOneWidget,
    );
    expect(find.byType(ShowProgressCard), findsNothing);
    expect(
      find.byKey(const ValueKey('concert_participantsEdit')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('concert_delete')), findsNothing);
    expect(
      tester
          .widgetList<ShowTeamAvatar>(find.byType(ShowTeamAvatar))
          .where((avatar) => avatar.recruiting),
      isEmpty,
    );
  });

  testWidgets('주소 아래에 저장한 위치의 지도를 그리고 좌표가 없는 공연에는 빈 칸을 남기지 않는다', (
    tester,
  ) async {
    const sample = FakeConcertRepository.sample;
    final located = sample.copyWith(
      coordinates: (latitude: 37.5484, longitude: 126.9201),
    );
    await _pump(tester, located);
    final map = find.byType(ConcertVenueMap);
    final address = find.text(sample.address!);
    final widget = tester.widget<ConcertVenueMap>(map);
    expect(widget.venue!.coordinates, located.coordinates);
    expect(widget.nativeAppKey, 'test');
    expect(tester.getSize(map).height, 120);
    expect(tester.getTopLeft(map).dx, tester.getTopLeft(address).dx);
    expect(tester.getTopLeft(map).dy - tester.getBottomLeft(address).dy, 4);
    await _pump(tester, sample);
    expect(map, findsNothing);
    expect(address, findsOneWidget);
  });

  testWidgets('정해진 날짜·시작과 종료 시각·장소를 화면 값으로 옮긴다', (tester) async {
    await _pump(
      tester,
      FakeConcertRepository.sample.copyWith(
        startTime: '19:00:00',
        endTime: '21:30:59',
      ),
    );

    final rows = _rows(tester);
    expect(rows.map((row) => row.value), [
      '2026.12.20 (일)',
      '19:00 – 21:30',
      '홍대 롤링홀',
      '500,000원',
    ]);
    expect(rows.map((row) => row.pending), [false, false, false, false]);
    expect(find.text(FakeConcertRepository.sample.address!), findsOneWidget);
  });

  testWidgets('전체 대관비를 목표 모집 팀과 주최 팀으로 나누고 원 미만은 버린다', (tester) async {
    await _pump(
      tester,
      FakeConcertRepository.sample.copyWith(
        rentalFee: 500002,
        recruitTeamCount: 2,
      ),
    );
    expect(find.textContaining('팀당 약 166,667원'), findsOneWidget);

    await _pump(tester, FakeConcertRepository.sample.copyWith(rentalFee: 0));
    expect(find.textContaining('팀당 약 0원'), findsOneWidget);

    await _pump(tester, FakeConcertRepository.sample.copyWith(rentalFee: null));
    expect(find.textContaining('팀당 약'), findsNothing);
  });

  testWidgets('정해지지 않은 값은 각 행을 미정 상태로 보인다', (tester) async {
    await _pump(
      tester,
      FakeConcertRepository.sample.copyWith(
        performDate: null,
        startTime: null,
        endTime: null,
        place: null,
      ),
    );

    expect(_rows(tester).map((row) => row.pending), [true, true, true, false]);
  });

  testWidgets('종료 시각이 없으면 시작 시각만 보인다', (tester) async {
    await _pump(
      tester,
      FakeConcertRepository.sample.copyWith(startTime: '09:05', endTime: null),
    );

    expect(_rows(tester)[1].value, '09:05');
    expect(_rows(tester)[1].pending, isFalse);
  });

  testWidgets('모집 요약은 조회만 보이고 주최자를 제외한 빈자리를 그린다', (tester) async {
    await _pump(tester, FakeConcertRepository.sample);

    final card = tester.widget<ShowProgressCard>(find.byType(ShowProgressCard));
    expect(card.actions, isEmpty);
    final avatars = tester
        .widgetList<ShowTeamAvatar>(find.byType(ShowTeamAvatar))
        .toList();
    expect(avatars.where((avatar) => avatar.recruiting).length, 2);
    expect(avatars.where((avatar) => !avatar.recruiting).length, 2);
    expect(avatars.where((avatar) => avatar.hostLabel != null).length, 1);
  });

  testWidgets('공고·주소·대관비가 없으면 값을 만들어 내지 않는다', (tester) async {
    await _pump(
      tester,
      FakeConcertRepository.sample.copyWith(
        recruitment: null,
        address: null,
        rentalFee: null,
      ),
    );

    expect(find.byType(ShowProgressCard), findsNothing);
    expect(_rows(tester).length, 3);
    expect(find.text(FakeConcertRepository.sample.address!), findsNothing);
    expect(
      tester
          .widget<ConcertParticipantsPreview>(
            find.byType(ConcertParticipantsPreview),
          )
          .recruiting,
      isFalse,
    );
  });

  testWidgets('판매·모집 마감 각각에서 실제 빈자리 표시와 진행 단계를 바꾼다', (tester) async {
    await _pump(tester, FakeConcertRepository.sample);
    final activeLabels = tester
        .widgetList<ShowTeamAvatar>(find.byType(ShowTeamAvatar))
        .where((avatar) => avatar.recruiting)
        .map((avatar) => avatar.name)
        .toSet();
    expect(activeLabels, hasLength(1));

    for (final (detail, stage) in [
      (
        FakeConcertRepository.sample.copyWith(
          recruitment: FakeConcertRepository.sample.recruitment!.copyWith(
            status: RecruitmentStatus.closed,
          ),
        ),
        ShowProgressStage.recruiting,
      ),
      (
        FakeConcertRepository.sample.copyWith(status: ConcertStatus.selling),
        ShowProgressStage.ticketSales,
      ),
    ]) {
      await _pump(tester, detail);

      expect(
        tester.widget<ShowProgressCard>(find.byType(ShowProgressCard)).stage,
        stage,
      );
      expect(
        tester
            .widget<ConcertParticipantsPreview>(
              find.byType(ConcertParticipantsPreview),
            )
            .recruiting,
        isFalse,
      );
      final placeholders = tester
          .widgetList<ShowTeamAvatar>(find.byType(ShowTeamAvatar))
          .where((avatar) => avatar.recruiting)
          .toList();
      expect(placeholders, hasLength(2));
      // 문구 자체를 고정하지 않고, 실제 캡션이 모집 중 상태와 구별되는지 검증한다.
      expect(
        placeholders
            .map((avatar) => avatar.name)
            .toSet()
            .intersection(activeLabels),
        isEmpty,
      );
    }
  });

  testWidgets('준비 상태라도 서버의 공고가 모집 중이면 빈자리와 모집 단계를 보인다', (tester) async {
    await _pump(
      tester,
      FakeConcertRepository.sample.copyWith(status: ConcertStatus.preparing),
    );
    expect(
      tester.widget<ShowProgressCard>(find.byType(ShowProgressCard)).stage,
      ShowProgressStage.recruiting,
    );
    expect(
      tester
          .widget<ConcertParticipantsPreview>(
            find.byType(ConcertParticipantsPreview),
          )
          .recruiting,
      isTrue,
    );
  });

  testWidgets('큰 모집 목표는 요약 수를 유지하되 빈자리 위젯을 제한한다', (tester) async {
    await _pump(
      tester,
      FakeConcertRepository.sample.copyWith(recruitTeamCount: 100),
    );

    expect(
      tester
          .widgetList<ShowTeamAvatar>(find.byType(ShowTeamAvatar))
          .where((avatar) => avatar.recruiting)
          .length,
      5,
    );
    expect(
      tester
          .widgetList<ConcertSection>(find.byType(ConcertSection))
          .last
          .summary,
      contains('101'),
    );
  });

  group('모집 공고 올리기 카드', () {
    final hostLeader = FakeConcertRepository.sample.copyWith(
      recruitment: null,
      myPermissions: const ConcertPermissions(
        isHostLeader: true,
        isTeamLeader: true,
      ),
    );

    testWidgets('공고가 없고 주최 대표자면 보이고, 누르면 알린다', (tester) async {
      var started = 0;
      await _pump(tester, hostLeader, onStartRecruitPost: () => started++);

      await tester.tap(
        find.descendant(
          of: find.byType(ShowProgressCard),
          matching: find.byType(AppButton),
        ),
      );
      expect(started, 1);
    });

    testWidgets('공고가 있거나 대표자가 아니거나 지난 공연이면 보이지 않는다', (tester) async {
      for (final detail in [
        hostLeader.copyWith(
          recruitment: FakeConcertRepository.sample.recruitment,
        ),
        hostLeader.copyWith(
          myPermissions: const ConcertPermissions(
            isHostLeader: false,
            isTeamLeader: true,
          ),
        ),
        hostLeader.copyWith(status: ConcertStatus.ended),
      ]) {
        await _pump(tester, detail, onStartRecruitPost: () {});
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is ShowProgressCard &&
                widget.stage == ShowProgressStage.beforeRecruit &&
                widget.actions.isNotEmpty,
          ),
          findsNothing,
        );
      }
    });

    testWidgets('작성 화면이 연결되지 않았으면 보이지 않는다', (tester) async {
      await _pump(tester, hostLeader);

      expect(find.byType(ShowProgressCard), findsNothing);
    });
  });

  group('공고 관리 버튼', () {
    Finder manageButton() => find.descendant(
      of: find.byType(ShowProgressCard),
      matching: find.byType(AppButton),
    );

    testWidgets('공고가 있고 주최 대표자면 보이고, 누르면 알린다', (tester) async {
      var managed = 0;
      await _pump(
        tester,
        FakeConcertRepository.sample.copyWith(
          myPermissions: const ConcertPermissions(
            isHostLeader: true,
            isTeamLeader: true,
          ),
        ),
        onManageRecruitPost: () => managed++,
      );

      await tester.tap(manageButton());
      expect(managed, 1);
    });

    testWidgets('주최 대표자가 아니면 보이지 않는다', (tester) async {
      await _pump(
        tester,
        FakeConcertRepository.sample,
        onManageRecruitPost: () {},
      );

      expect(manageButton(), findsNothing);
    });
  });

  group('공고 보기 버튼', () {
    testWidgets('공고가 있으면 참여자 누구에게나 보이고, 누르면 알린다', (tester) async {
      var viewed = 0;
      await _pump(
        tester,
        FakeConcertRepository.sample,
        onViewRecruitPost: () => viewed++,
      );

      await tester.tap(find.widgetWithText(AppButton, '공고 보기'));
      expect(viewed, 1);
    });

    testWidgets('주최 대표자는 공고 관리와 공고 보기를 나란히 본다', (tester) async {
      await _pump(
        tester,
        FakeConcertRepository.sample.copyWith(
          myPermissions: const ConcertPermissions(
            isHostLeader: true,
            isTeamLeader: true,
          ),
        ),
        onManageRecruitPost: () {},
        onViewRecruitPost: () {},
      );

      final labels = tester
          .widgetList<AppButton>(
            find.descendant(
              of: find.byType(ShowProgressCard),
              matching: find.byType(AppButton),
            ),
          )
          .map((button) => button.label);
      expect(labels, ['공고 관리', '공고 보기']);
    });

    testWidgets('연결하지 않으면 보이지 않는다', (tester) async {
      await _pump(tester, FakeConcertRepository.sample);

      expect(find.text('공고 보기'), findsNothing);
    });
  });
}
