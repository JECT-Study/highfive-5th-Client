import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/models/ticket_preview_concert.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_audience_preview.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_preview_setlists.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/loading_view.dart';

const _band = TicketPreviewBand(
  name: '새벽 밴드',
  order: 1,
  setlistPreview: ['파란빛', '우체국 앞에서'],
  setlistTotalCount: 7,
);

Widget _preview({
  int? price,
  String? address,
  String? place,
  Widget venueMap = const SizedBox.expand(),
  Future<List<TicketPreviewBand>> Function()? loadBands,
}) => MaterialApp(
  theme: AppTheme.appDefault,
  home: Scaffold(
    body: SingleChildScrollView(
      child: TicketAudiencePreview(
        concert: TicketPreviewConcert(address: address),
        concertPlace: place,
        venueMap: venueMap,
        draft: LiveTicketPageDraft(
          price: price,
          salesLimit: 10,
          bankName: '테스트 은행',
          accountNumber: '0',
          accountHolder: '주최자',
          policyConfirmed: true,
        ),
        loadPreviewBands: loadBands,
      ),
    ),
  ),
);

void main() {
  for (final price in [null, 15000]) {
    testWidgets('${price == null ? '무료' : '유료'} 미리보기는 장소와 주소 바로 아래에 지도를 표시한다', (
      tester,
    ) async {
      const mapKey = ValueKey('testVenueMap');
      const place = '작은 극장';
      const address = '서울 마포구 예시로 10';
      await tester.pumpWidget(
        _preview(
          price: price,
          place: place,
          address: address,
          venueMap: const SizedBox.expand(key: mapKey),
        ),
      );
      final map = find.byKey(mapKey);
      final location = find.textContaining(address);
      expect(tester.widget<Text>(location).data, contains(place));
      expect(
        tester.getTopLeft(map).dy,
        greaterThan(tester.getBottomLeft(location).dy),
      );
      expect(tester.getSize(map).height, 110);
      expect(tester.getSize(map).width, tester.getSize(location).width);
    });
  }

  testWidgets('라인업 실패 후 연속 재시도해도 요청 한 건으로 복구한다', (tester) async {
    final requests = <Completer<List<TicketPreviewBand>>>[];
    Future<List<TicketPreviewBand>> load() {
      final request = Completer<List<TicketPreviewBand>>();
      requests.add(request);
      return request.future;
    }

    await tester.pumpWidget(_preview(loadBands: load));
    expect(requests, hasLength(1));
    expect(find.byType(LoadingView), findsOneWidget);
    requests.single.completeError(StateError('테스트 조회 실패'));
    await tester.pumpAndSettle();

    final retry = find.byType(AppButton);
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.tap(retry);
    await tester.pump();

    expect(requests, hasLength(2));
    expect(retry, findsNothing);
    expect(find.byType(LoadingView), findsOneWidget);

    requests.last.complete([_band]);
    await tester.pumpAndSettle();
    expect(find.byType(LoadingView), findsNothing);
    expect(find.byType(TicketPreviewSetlists), findsOneWidget);
    expect(find.textContaining(_band.setlistPreview.first), findsOneWidget);
    expect(requests, hasLength(2));
  });

  testWidgets('셋리스트를 접고 펴도 전체 곡 수와 공개된 두 곡이 구분된다', (tester) async {
    await tester.pumpWidget(_preview(loadBands: () async => [_band]));
    await tester.pumpAndSettle();

    final cards = find.byType(TicketPreviewSetlists);
    final card = find.descendant(of: cards, matching: find.text(_band.name));
    final count = find.textContaining(
      RegExp('${_band.setlistTotalCount}곡.*${_band.setlistPreview.length}곡'),
    );
    for (final song in _band.setlistPreview) {
      expect(find.textContaining(song), findsOneWidget);
    }
    expect(count, findsOneWidget);
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();

    expect(count, findsNothing);
    expect(find.textContaining('${_band.setlistTotalCount}곡'), findsOneWidget);
    for (final song in _band.setlistPreview) {
      expect(find.textContaining(song), findsNothing);
    }

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(count, findsOneWidget);
    for (final song in _band.setlistPreview) {
      expect(find.textContaining(song), findsOneWidget);
    }
  });

  testWidgets('무료 티켓은 QR 확인과 취소 안내만 남기고 유료 결제·환불 설명을 숨긴다', (tester) async {
    final deposit = find.textContaining('온라인 입금');
    final onsite = find.textContaining('현장 결제');
    final refund = find.textContaining('환불');

    await tester.pumpWidget(_preview(price: 10000));
    expect(deposit, findsWidgets);
    expect(onsite, findsWidgets);
    expect(refund, findsWidgets);

    await tester.pumpWidget(_preview());
    expect(deposit, findsNothing);
    expect(onsite, findsNothing);
    expect(refund, findsNothing);
    expect(find.textContaining('QR'), findsWidgets);
    expect(find.textContaining('취소 마감'), findsWidgets);
  });
}
