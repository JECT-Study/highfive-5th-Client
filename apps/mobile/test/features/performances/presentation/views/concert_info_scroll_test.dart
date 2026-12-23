import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/performances/data/repositories/concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/models/concert_participant.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_management_providers.dart';
import 'package:highfive/features/performances/presentation/views/concert_detail_view.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_info_tab.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_participants_preview.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_section.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_venue_map.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_tab_list.dart';
import 'package:highfive/shared/widgets/error_view.dart';
import 'package:highfive/shared/widgets/loading_view.dart';
import 'package:highfive/shared/widgets/show/show_lineup_item.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

import '../../../../helpers/concert_map_channels.dart';

class _Concerts implements ConcertRepository {
  ConcertDetail detail = FakeConcertRepository.sample.copyWith(
    coordinates: (latitude: 37.55, longitude: 126.92),
    status: ConcertStatus.selling,
  );

  @override
  Future<ConcertDetail> fetchDetail(int concertId) async => detail;
}

class _Participants extends FakeConcertParticipantsRepository {
  _Participants({required super.participants});

  Object? failure;

  @override
  Future<ConcertRoster> fetchParticipants(int concertId) async {
    if (failure case final error?) throw error;
    return super.fetchParticipants(concertId);
  }
}

void main() {
  for (final teams in [2, 4, 20]) {
    testWidgets('실제 INFO $teams팀: 화면 밖 공연장 레이어만 제외하고 왕복·갱신·탭 전환에 지도를 보존한다', (
      tester,
    ) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(390, 720);
      addTearDown(tester.view.reset);
      final observed = ConcertMapChannels(tester);
      final creates = observed.views;
      final mapCalls = observed.mapCalls;
      final gestures = observed.platformCalls;
      final concerts = _Concerts();
      final participants = _Participants(
        participants: {
          12: [
            for (var i = 0; i < teams; i++)
              FakeConcertParticipantsRepository.sample.first.copyWith(
                bandId: i + 1,
                name: '팀 $i',
                setlistTotalCount: 2,
              ),
          ],
        },
      );
      var lineupOpens = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            concertRepositoryProvider.overrideWithValue(concerts),
            concertParticipantsRepositoryProvider.overrideWithValue(
              participants,
            ),
            concertManagementRepositoryProvider.overrideWith(
              (ref) => FakeConcertManagementRepository(
                ref.watch(concertRepositoryProvider),
                ref.watch(concertParticipantsRepositoryProvider),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: ConcertDetailView(
              concertId: 12,
              nativeAppKey: 'info-scroll-$teams',
              onBack: () {},
              onEdit: null,
              onBandTap: (_) async => lineupOpens++,
              ticketOverviewBuilder: (_) => const SizedBox(height: 180),
              clock: () => DateTime(2026, 12, 20),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(creates, hasLength(1));
      observed.signalReady();
      await tester.pumpAndSettle();
      expect(observed.readyReplies, 1);
      expect(find.byType(LoadingView), findsNothing);
      final map = find.byType(ConcertVenueMap, skipOffstage: false);
      final view = find.byType(UiKitView, skipOffstage: false);
      final original = tester.element(view);
      final originalMap = tester.widget<KakaoMap>(
        find.byType(KakaoMap, skipOffstage: false),
      );
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      final extent = position.maxScrollExtent;
      final address = find.text(concerts.detail.address!);
      expect(tester.getSize(map).height, 120);
      expect(tester.getTopLeft(map).dx, tester.getTopLeft(address).dx);
      expect(tester.getTopLeft(map).dy - tester.getBottomLeft(address).dy, 4);
      expect(tester.getRect(find.byType(ConcertInfoTab)).width, 390);
      int layers() => tester.layers.whereType<PlatformViewLayer>().length;
      position.jumpTo(tester.getTopLeft(map).dy - 300);
      await tester.pump();
      expect(layers(), 1);
      final visibleOffset = position.pixels;
      gestures.clear();
      await tester.dragFrom(tester.getCenter(map), const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(position.pixels - visibleOffset, 80);
      expect(gestures, contains('rejectGesture'));
      final movement = await tester.startGesture(tester.getCenter(map));
      await movement.moveBy(const Offset(0, 40));
      await movement.moveBy(const Offset(0, 30));
      await tester.pump();
      expect(mapCalls.last, 'pause');
      await movement.up();
      await tester.pumpAndSettle();
      expect(mapCalls.last, 'resume');
      position.jumpTo(visibleOffset);
      await tester.pump();
      // 작은 지도를 누르면 큰 지도가 열리고, 닫으면 보던 자리로 돌아온다.
      await tester.tapAt(tester.getCenter(map));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final close = find.byKey(ConcertVenueMap.closeKey);
      expect(close, findsOneWidget);
      expect(creates, hasLength(2));
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(close, findsNothing);
      expect(position.pixels, visibleOffset);
      await tester.dragFrom(
        Offset(30, tester.getCenter(map).dy),
        const Offset(0, -100),
      );
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(visibleOffset));
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      final venueSection = find.ancestor(
        of: map,
        matching: find.byType(ConcertSection, skipOffstage: false),
      );
      final venueBottom = tester.getBottomLeft(venueSection).dy;
      final viewportTop = tester.getTopLeft(find.byType(CustomScrollView)).dy;
      if (teams >= 4) {
        expect(venueBottom, lessThanOrEqualTo(viewportTop));
        expect(layers(), 0, reason: '공연장 전체가 화면 밖이면 지도 합성도 제외한다');
      }
      printOnFailure(
        'INFO teams=$teams extent=$extent venueBottom=$venueBottom '
        'viewportTop=$viewportTop offscreenLayers=${layers()}',
      );
      await tester.ensureVisible(find.byType(ShowLineupItem).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ShowLineupItem).last);
      await tester.pumpAndSettle();
      expect(lineupOpens, 1);
      position.jumpTo(0);
      await tester.pump();
      Finder tab(int index) => find
          .descendant(
            of: find.byType(AppTabList),
            matching: find.byType(InkWell),
          )
          .at(index);
      await tester.tap(tab(1));
      await tester.pumpAndSettle();
      expect(layers(), 0);
      expect(tester.element(view), same(original));
      await tester.tap(tab(0));
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ConcertDetailView)),
      );
      // 같은 좌표에서 요약의 유무가 바뀌어도 지도 형제를 교체하지 않는다.
      concerts.detail = concerts.detail.copyWith(recruitment: null);
      container.invalidate(concertDetailProvider(12));
      await tester.pumpAndSettle();
      final refresh = tester
          .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
          .show();
      await tester.pumpAndSettle();
      await refresh;
      concerts.detail = concerts.detail.copyWith(status: ConcertStatus.ended);
      container.invalidate(concertDetailProvider(12));
      await tester.pumpAndSettle();
      expect(tester.element(view), same(original));
      concerts.detail = concerts.detail.copyWith(status: ConcertStatus.selling);
      container.invalidate(concertDetailProvider(12));
      await tester.pumpAndSettle();
      participants.failure = const NetworkException();
      container.invalidate(concertParticipantsProvider(12));
      await tester.pump();
      await tester.pump();
      final retry = find.descendant(
        of: find.byType(ConcertParticipantsPreview, skipOffstage: false),
        matching: find.byType(ErrorView, skipOffstage: false),
        skipOffstage: false,
      );
      await tester.ensureVisible(retry);
      await tester.pump();
      participants.failure = null;
      await tester.tap(
        find.descendant(of: retry, matching: find.byType(AppButton)),
      );
      await tester.pumpAndSettle();
      position.jumpTo(visibleOffset);
      await tester.pumpAndSettle();
      expect(layers(), 1);
      expect(tester.element(view), same(original));
      expect(tester.widget<KakaoMap>(find.byType(KakaoMap)), same(originalMap));
      // 작은 지도 하나와 잠깐 연 큰 지도 하나뿐이다.
      expect(creates, hasLength(2));
      expect(observed.sdkCalls, ['initialize']);
      expect(observed.readyReplies, 1);
      expect(mapCalls.where((call) => call == 'addPoiStyle'), hasLength(1));
      expect(mapCalls.where((call) => call == 'addPoi'), hasLength(1));
      printOnFailure(
        'INFO teams=$teams returnedLayers=${layers()} creates=${creates.length} '
        'initialize=${observed.sdkCalls.length} ready=${observed.readyReplies} '
        'styles=${observed.styles} pins=${observed.pins}',
      );
      expect(tester.takeException(), isNull);
      concerts.detail = concerts.detail.copyWith(myBandIds: []);
      container.invalidate(concertDetailProvider(12));
      await tester.pumpAndSettle();
      expect(find.byKey(ConcertDetailView.forbiddenKey), findsOneWidget);
      expect(map, findsNothing);
      expect(layers(), 0);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }
}
