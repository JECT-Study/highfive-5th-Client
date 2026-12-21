import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/models/concert_venue.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_venue_map.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/error_view.dart';
import 'package:highfive/shared/widgets/loading_view.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

import '../../../../helpers/concert_map_channels.dart';

void main() {
  for (final embedded in [true, false]) {
    testWidgets(
      embedded
          ? '준비와 핀 등록이 끝난 임베디드 지도 위 세로 드래그는 부모를 스크롤한다'
          : '일반 지도 위 세로 드래그의 기존 플랫폼별 입력 우선권을 유지한다',
      (tester) async {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        final platform = defaultTargetPlatform;
        final observed = ConcertMapChannels(tester);
        final sdkCalls = observed.sdkCalls;
        final views = observed.views;
        final mapCalls = observed.mapCalls;
        final platformCalls = observed.platformCalls;
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.concertDark,
            home: Scaffold(
              body: SingleChildScrollView(
                controller: scroll,
                child: Column(
                  children: [
                    const SizedBox(height: 200),
                    SizedBox(
                      height: 120,
                      child: ConcertVenueMap(
                        nativeAppKey: 'scroll-${platform.name}-$embedded',
                        embedded: embedded,
                        venue: const ConcertVenue(
                          name: '공연장',
                          address: '서울 마포구',
                          latitude: 37.548,
                          longitude: 126.922,
                        ),
                      ),
                    ),
                    const SizedBox(height: 1000),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(views, hasLength(1));
        observed.signalReady();
        await tester.pumpAndSettle();
        expect(observed.readyReplies, 1);
        expect(find.byType(LoadingView), findsNothing);
        expect(find.byType(ErrorView), findsNothing);
        expect(mapCalls.where((method) => method == 'addPoi'), hasLength(1));
        expect(sdkCalls, ['initialize']);
        final callsBeforeDrag = List<String>.of(mapCalls);
        final map = tester.widget<KakaoMap>(find.byType(KakaoMap));
        final before = scroll.offset;

        await tester.dragFrom(
          tester.getCenter(find.byType(KakaoMap)),
          const Offset(0, -100),
        );
        await tester.pumpAndSettle();

        final movement = scroll.offset - before;
        final expectedMovement = embedded || platform == TargetPlatform.iOS
            ? 80.0
            : 0.0;
        printOnFailure(
          'venue-map platform=${platform.name} embedded=$embedded '
          'movement=$movement creates=${views.length} '
          'sdk=$sdkCalls map=$mapCalls platform=$platformCalls',
        );
        expect(movement, expectedMovement);
        expect(map.forceGesture, !embedded);
        expect(tester.widget<KakaoMap>(find.byType(KakaoMap)), same(map));
        expect(views, hasLength(1));
        expect(sdkCalls, ['initialize']);
        expect(mapCalls, callsBeforeDrag);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  }
}
