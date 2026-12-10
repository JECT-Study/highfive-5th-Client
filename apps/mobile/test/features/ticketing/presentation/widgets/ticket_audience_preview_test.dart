import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/sdk/link_opener.dart';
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

class _RecordingLinkOpener extends LinkOpener {
  final urls = <Uri>[];

  @override
  Future<bool> openWeb(String url) async {
    urls.add(Uri.parse(url));
    return false;
  }
}

Widget _preview({
  int? price,
  String? address,
  String? place,
  LinkOpener linkOpener = const LinkOpener(),
  Future<List<TicketPreviewBand>> Function()? loadBands,
}) => MaterialApp(
  theme: AppTheme.appDefault,
  home: Scaffold(
    body: SingleChildScrollView(
      child: TicketAudiencePreview(
        concert: TicketPreviewConcert(address: address),
        concertPlace: place,
        linkOpener: linkOpener,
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
  testWidgets('장소명만 있으면 지도 검색을 숨기고 등록 주소만 카카오맵에 전달한다', (tester) async {
    final opener = _RecordingLinkOpener();
    final map = find.byKey(const ValueKey('ticketPreview_mapSearch'));
    const place = '같은 이름의 공연장';
    const address = '서울 마포구 예시로 10 A/B #2';
    await tester.pumpWidget(
      _preview(place: place, address: '  ', linkOpener: opener),
    );
    expect(find.text(place), findsOneWidget);
    expect(map, findsNothing);

    await tester.pumpWidget(
      _preview(place: place, address: address, linkOpener: opener),
    );
    await tester.ensureVisible(map);
    await tester.tap(map);
    await tester.pumpAndSettle();
    final uri = opener.urls.single;
    expect(uri.origin, 'https://map.kakao.com');
    expect(uri.pathSegments, ['link', 'search', address]);
    expect(uri.hasFragment, isFalse);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.textContaining(address), findsOneWidget);
  });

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
