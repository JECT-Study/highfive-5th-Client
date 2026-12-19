import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/models/concert_venue.dart';
import 'package:highfive/features/performances/presentation/views/concert_venue_confirmation_view.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/error_view.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

const _venue = ConcertVenue(
  name: '롤링홀',
  address: '서울 마포구 어울마당로 35',
  latitude: 37.5484,
  longitude: 126.9201,
);
const _openKey = ValueKey('openVenueConfirm');

Future<void> _open(
  WidgetTester tester,
  ValueChanged<ConcertVenue?> onReturn, {
  ConcertVenue venue = _venue,
}) async {
  final messenger = tester.binding.defaultBinaryMessenger;
  final channel = ChannelType.sdk.channel;
  messenger.setMockMethodCallHandler(channel, (call) async {
    throw PlatformException(code: 'unavailable');
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.concertDark,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            key: _openKey,
            onPressed: () async {
              final selection = await Navigator.of(context).push<ConcertVenue>(
                MaterialPageRoute(
                  builder: (_) => ConcertVenueConfirmationView(
                    venue: venue,
                    nativeAppKey: 'test',
                  ),
                ),
              );
              onReturn(selection);
            },
            child: const Text('열기'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(_openKey));
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester) async {
  final button = find.byKey(ConcertVenueConfirmationView.confirmKey);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

AppButton _confirmButton(WidgetTester tester) => tester.widget<AppButton>(
  find.byKey(ConcertVenueConfirmationView.confirmKey),
);

void main() {
  testWidgets('위치가 없는 검색 결과는 확정할 수 없고 다시 검색하면 선택을 비운다', (tester) async {
    for (final (lat, lng) in <(double?, double?)>[
      (null, null),
      (37.5484, null),
      (91, 126.9201),
    ]) {
      final results = <ConcertVenue?>[];
      await _open(
        tester,
        results.add,
        venue: ConcertVenue(
          name: _venue.name,
          address: _venue.address,
          latitude: lat,
          longitude: lng,
        ),
      );
      expect(find.byType(ErrorView), findsOneWidget);
      expect(find.byKey(ConcertVenueConfirmationView.detailKey), findsNothing);
      expect(find.byKey(ConcertVenueConfirmationView.confirmKey), findsNothing);
      await tester.tap(find.byKey(ConcertVenueConfirmationView.searchAgainKey));
      await tester.pumpAndSettle();
      expect(results, [null]);
    }
  });

  testWidgets('위치 확인에서 3버튼 탐색 여백을 한 번만 적용한다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 800)
      ..viewPadding = const FakeViewPadding(bottom: 48)
      ..padding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.reset);
    await _open(tester, (_) {});
    final button = find.byKey(ConcertVenueConfirmationView.confirmKey);
    expect(tester.getBottomLeft(button).dy, 800 - 48 - AppSpacing.x2);
  });

  testWidgets('상세 주소를 비워도 장소와 주소를 확인한 뒤 선택할 수 있다', (tester) async {
    final results = <ConcertVenue?>[];
    await _open(tester, results.add);
    expect(find.text(_venue.name), findsOneWidget);
    expect(find.text(_venue.address), findsOneWidget);
    expect(results, isEmpty);
    await _confirm(tester);
    expect(results.single?.name, _venue.name);
    expect(results.single?.address, _venue.address);
    expect(results.single?.coordinates, _venue.coordinates);
  });

  testWidgets('총 주소 길이를 검사하고 제한 이내로 고치면 상세 주소를 함께 반환한다', (tester) async {
    final results = <ConcertVenue?>[];
    final venue = ConcertVenue(
      name: '홀',
      address: '가' * 196,
      latitude: _venue.latitude,
      longitude: _venue.longitude,
    );
    await _open(tester, results.add, venue: venue);
    final input = find.byKey(ConcertVenueConfirmationView.detailKey);
    await tester.enterText(input, 'A동B층');
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'A동B층',
    );
    expect(_confirmButton(tester).onPressed, isNull);
    expect(find.textContaining('200자'), findsOneWidget);
    expect(results, isEmpty);
    await tester.enterText(input, ' B2층 ');
    await tester.pumpAndSettle();
    await _confirm(tester);
    expect(results.single?.address, '${venue.address} B2층');
  });

  testWidgets('장소명 길이가 긴 결과에서 다시 검색하면 미확정 값을 버린다', (tester) async {
    final results = <ConcertVenue?>[];
    final venue = ConcertVenue(
      name: '가' * (ConcertVenue.nameMaxLength + 1),
      address: _venue.address,
      latitude: _venue.latitude,
      longitude: _venue.longitude,
    );
    await _open(tester, results.add, venue: venue);
    expect(_confirmButton(tester).onPressed, isNull);
    final again = find.byKey(ConcertVenueConfirmationView.searchAgainKey);
    await tester.ensureVisible(again);
    await tester.tap(again);
    await tester.pumpAndSettle();
    expect(results, [null]);
  });

  testWidgets('입력 후 버튼이 다시 그려지기 전에 확정해도 최신 주소의 길이를 검사한다', (tester) async {
    final results = <ConcertVenue?>[];
    await _open(tester, results.add);
    await tester.enterText(
      find.byKey(ConcertVenueConfirmationView.detailKey),
      '가' * ConcertVenue.addressMaxLength,
    );
    await tester.tap(find.byKey(ConcertVenueConfirmationView.confirmKey));
    await tester.pumpAndSettle();
    expect(results, isEmpty);
    expect(_confirmButton(tester).onPressed, isNull);
  });

  testWidgets('작은 화면에 키보드가 있어도 스크롤해 장소를 확정할 수 있다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.view.viewInsets = const FakeViewPadding(bottom: 275);
    addTearDown(tester.view.reset);
    final results = <ConcertVenue?>[];
    await _open(tester, results.add);
    final input = find.byKey(ConcertVenueConfirmationView.detailKey);
    await tester.ensureVisible(input);
    await tester.enterText(input, '지하 1층');
    await tester.pump();
    await _confirm(tester);
    expect(tester.takeException(), isNull);
    expect(results.single?.address, '${_venue.address} 지하 1층');
  });
}
