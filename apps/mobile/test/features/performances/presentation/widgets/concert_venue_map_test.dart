import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/models/concert_venue.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_venue_map.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/error_view.dart';
import 'package:highfive/shared/widgets/loading_view.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

Widget _map(double? latitude, double? longitude) => MaterialApp(
  theme: AppTheme.concertDark,
  home: Scaffold(
    body: ConcertVenueMap(
      nativeAppKey: 'test',
      venue: ConcertVenue(
        name: '공연장',
        address: '서울 마포구',
        latitude: latitude,
        longitude: longitude,
      ),
    ),
  ),
);

void main() {
  testWidgets('좌표가 없거나 유효하지 않으면 지도를 시작하지 않는다', (tester) async {
    for (final (lat, lng) in <(double?, double?)>[
      (null, null),
      (null, 127),
      (37, null),
      (double.nan, 127),
      (37, double.infinity),
      (-91, 127),
      (37, 181),
    ]) {
      await tester.pumpWidget(_map(lat, lng));
      expect(find.byType(Text), findsOneWidget);
      expect(find.byType(LoadingView), findsNothing);
      expect(find.byType(KakaoMap), findsNothing);
    }
  });

  testWidgets('SDK 초기화에 실패해도 다시 시도할 수 있다', (tester) async {
    var calls = 0;
    final messenger = tester.binding.defaultBinaryMessenger;
    final channel = ChannelType.sdk.channel;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls++;
      throw PlatformException(code: 'unavailable');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(_map(37.548, 126.922));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.byType(ErrorView), findsOneWidget);

    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.byType(ErrorView), findsOneWidget);
  });
}
