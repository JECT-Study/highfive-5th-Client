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

Widget _map(double? latitude, double? longitude, {String appKey = 'test'}) =>
    MaterialApp(
      theme: AppTheme.concertDark,
      home: Scaffold(
        body: ConcertVenueMap(
          nativeAppKey: appKey,
          venue: ConcertVenue(
            name: '공연장',
            address: '서울 마포구',
            latitude: latitude,
            longitude: longitude,
          ),
        ),
      ),
    );

({List<String> sdkKeys, List<int> views}) _observeMap(WidgetTester tester) {
  final sdkKeys = <String>[];
  final views = <int>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  final sdk = ChannelType.sdk.channel;
  messenger.setMockMethodCallHandler(sdk, (call) async {
    sdkKeys.add(call.arguments['appKey'] as String);
    return null;
  });
  messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
    call,
  ) async {
    if (call.method == 'create') views.add(call.arguments['id'] as int);
    return null;
  });
  addTearDown(() {
    messenger.setMockMethodCallHandler(sdk, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
  });
  return (sdkKeys: sdkKeys, views: views);
}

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

  testWidgets('같은 장소를 새로고침하면 기존 iOS 지도를 유지하고 좌표나 키가 바뀔 때만 교체한다', (
    tester,
  ) async {
    final observed = _observeMap(tester);
    Future<KakaoMap> show(double latitude, {String appKey = 'first'}) async {
      await tester.pumpWidget(_map(latitude, 126.922, appKey: appKey));
      await tester.pump();
      return tester.widget<KakaoMap>(find.byType(KakaoMap));
    }

    final first = await show(37.548);
    final view = tester.widget<UiKitView>(find.byType(UiKitView));
    expect(await show(37.548), same(first));
    expect(tester.widget<UiKitView>(find.byType(UiKitView)), same(view));
    expect(observed.views, hasLength(1));

    final moved = await show(37.551);
    expect(moved.option?.position, const LatLng(37.551, 126.922));
    expect(observed.views, hasLength(2));
    expect(observed.sdkKeys, ['first']);
    await show(37.551, appKey: 'second');
    expect(observed.views.toSet(), hasLength(3));
    expect(observed.sdkKeys, ['first', 'second']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('지도 오류 후 재시도는 해당 지도만 다시 만들고 늦게 도착한 이전 오류는 무시한다', (tester) async {
    final observed = _observeMap(tester);
    await tester.pumpWidget(_map(37.548, 126.922, appKey: 'retry'));
    await tester.pump();
    final first = tester.widget<KakaoMap>(find.byType(KakaoMap));
    first.onMapError!(StateError('failed'));
    await tester.pumpAndSettle();
    expect(find.byType(ErrorView), findsOneWidget);

    await tester.tap(find.byType(AppButton));
    await tester.pump();
    await tester.pump();
    first.onMapError!(StateError('stale'));
    await tester.pump();
    expect(find.byType(KakaoMap), findsOneWidget);
    expect(observed.views.toSet(), hasLength(2));
    expect(observed.sdkKeys, ['retry']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
