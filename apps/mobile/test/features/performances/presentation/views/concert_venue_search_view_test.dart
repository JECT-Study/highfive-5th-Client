import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/data/dto/kakao_venue_page_dto.dart';
import 'package:highfive/features/performances/data/services/kakao_venue_search.dart';
import 'package:highfive/features/performances/models/concert_venue.dart';
import 'package:highfive/features/performances/presentation/providers/kakao_venue_search_provider.dart';
import 'package:highfive/features/performances/presentation/views/concert_venue_search_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/show/location_list_item.dart';

const _openKey = ValueKey('openVenueSearch');
const _moreKey = ValueKey('venueSearch_more');
const _retryKey = ValueKey('venueSearch_retry');

final _mapo = ConcertVenue(
  name: '라이브홀',
  address: '서울 마포구 와우산로 12',
  latitude: 37.548,
  longitude: 126.922,
);
final _jongno = ConcertVenue(
  name: '라이브홀',
  address: '서울 종로구 대학로 34',
  latitude: 37.581,
  longitude: 127.001,
);

class _HongdaeSearch extends KakaoVenueSearchService {
  _HongdaeSearch(super.javascriptAppKey);

  @override
  Future<KakaoVenuePageDto> search(String query, int page) async {
    final venue = query == '홍대 공연장';
    return KakaoVenuePageDto({
      'status': 'OK',
      'items': [
        {
          'place_name': venue ? _mapo.name : '홍대입구역',
          'category_name': venue ? '문화시설 > 공연장,연극극장' : '지하철역',
          'address_name': venue ? _mapo.address : '서울 마포구 양화로',
          'x': venue ? _mapo.longitude.toString() : '126.923',
          'y': venue ? _mapo.latitude.toString() : '37.557',
        },
      ],
      'totalCount': 1,
      'hasNext': false,
    });
  }
}

VenueSearchPage _page(
  List<ConcertVenue> items, {
  int? total,
  bool more = false,
}) => VenueSearchPage(
  items: items,
  totalCount: total ?? items.length,
  hasNext: more,
);

Future<void> _open(
  WidgetTester tester,
  VenueSearch search, {
  ValueChanged<ConcertVenue?>? onSelected,
  Future<ConcertVenue?> Function(ConcertVenue)? onConfirmVenue,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.concertDark,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            key: _openKey,
            onPressed: () async {
              final venue = await Navigator.of(context).push<ConcertVenue>(
                MaterialPageRoute(
                  builder: (_) => ConcertVenueSearchView(
                    javascriptAppKey: '',
                    search: search,
                    onConfirmVenue: onConfirmVenue ?? (_) async => null,
                  ),
                ),
              );
              onSelected?.call(venue);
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

Future<void> _submit(WidgetTester tester, String query) async {
  await tester.enterText(find.byType(TextField), query);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pump();
}

void main() {
  testWidgets('지역을 검색하면 공연장이 일반 장소보다 먼저 나오고 선택한 주소와 좌표를 전달한다', (tester) async {
    ConcertVenue? selection;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          kakaoVenueSearchFactoryProvider.overrideWithValue(_HongdaeSearch.new),
        ],
        child: MaterialApp(
          theme: AppTheme.concertDark,
          home: ConcertVenueSearchView(
            javascriptAppKey: '',
            onConfirmVenue: (venue) async {
              selection = venue;
              return null;
            },
          ),
        ),
      ),
    );

    await _submit(tester, '홍대');
    await tester.pumpAndSettle();
    final rows = find.byType(LocationListItem);
    expect(tester.widgetList<LocationListItem>(rows).map((row) => row.name), [
      _mapo.name,
      '홍대입구역',
    ]);
    await tester.tap(rows.first);
    await tester.pumpAndSettle();
    expect(selection?.address, _mapo.address);
    expect(selection?.coordinates, _mapo.coordinates);
  });

  testWidgets('키보드와 오른쪽 안전 영역을 피해 검색어를 입력하고 장소를 고른다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(404, 568)
      ..padding = const FakeViewPadding(right: 84)
      ..viewPadding = const FakeViewPadding(right: 84, bottom: 34);
    addTearDown(tester.view.reset);
    ConcertVenue? selection;
    await _open(
      tester,
      (_, _) async => _page([_mapo]),
      onConfirmVenue: (venue) async => venue,
      onSelected: (venue) => selection = venue,
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    expect(tester.getRect(field).right, lessThanOrEqualTo(320));
    expect(tester.getRect(field).bottom, lessThanOrEqualTo(268));
    await _submit(tester, '공연장');
    await tester.pumpAndSettle();
    final result = find.byType(LocationListItem);
    await tester.ensureVisible(result);
    await tester.pumpAndSettle();
    await tester.tap(result);
    await tester.pumpAndSettle();
    expect(selection, _mapo);
  });

  testWidgets('다시 검색하면 목록을 유지하고 최종 확인한 장소와 상세 주소만 반환한다', (tester) async {
    ConcertVenue? selection;
    final queries = <(String, int)>[];
    final choices = <ConcertVenue>[];
    var confirm = Completer<ConcertVenue?>();
    await _open(
      tester,
      (query, page) async {
        queries.add((query, page));
        return _page([_mapo, _jongno]);
      },
      onSelected: (venue) => selection = venue,
      onConfirmVenue: (venue) {
        choices.add(venue);
        return confirm.future;
      },
    );

    await _submit(tester, ' 라이브홀 ');
    await tester.pumpAndSettle();
    expect(queries, [('라이브홀', 1)]);
    expect(find.byType(LocationListItem), findsNWidgets(2));

    await tester.tap(find.text(_mapo.address));
    await tester.tap(find.text(_jongno.address));
    expect(choices, [_mapo]);
    confirm.complete(null);
    await tester.pumpAndSettle();
    expect(selection, isNull);
    expect(find.byType(LocationListItem), findsNWidgets(2));
    expect(queries, [('라이브홀', 1)]);

    confirm = Completer<ConcertVenue?>();
    await tester.tap(find.text(_jongno.address));
    expect(choices, [_mapo, _jongno]);
    expect(selection, isNull);
    final confirmed = _jongno.withAddressDetail('지하 2층');
    confirm.complete(confirmed);
    await tester.pumpAndSettle();
    expect(selection?.name, _jongno.name);
    expect(selection?.address, confirmed.address);
    expect(selection?.latitude, _jongno.latitude);
    expect(selection?.longitude, _jongno.longitude);
  });

  testWidgets('새 검색 뒤 도착한 이전 결과를 보여주지 않고 입력을 지우면 목록도 비운다', (tester) async {
    final older = Completer<VenueSearchPage>();
    final latest = Completer<VenueSearchPage>();
    final queries = <String>[];
    await _open(tester, (query, _) {
      queries.add(query);
      return query == '마포' ? older.future : latest.future;
    });

    await _submit(tester, '마포');
    await _submit(tester, '종로');
    latest.complete(_page([_jongno]));
    await tester.pump();
    expect(find.text(_jongno.address), findsOneWidget);

    older.complete(_page([_mapo]));
    await tester.pump();
    expect(find.text(_mapo.address), findsNothing);
    expect(find.text(_jongno.address), findsOneWidget);

    await tester.tap(find.byTooltip('검색어 지우기'));
    await tester.pumpAndSettle();
    expect(queries, ['마포', '종로']);
    expect(find.byType(LocationListItem), findsNothing);
  });

  testWidgets('입력을 지운 뒤 완료한 검색은 장소 목록을 복원하지 않는다', (tester) async {
    final pending = Completer<VenueSearchPage>();
    await _open(tester, (_, _) => pending.future);
    await _submit(tester, '라이브홀');
    await tester.tap(find.byTooltip('검색어 지우기'));
    pending.complete(_page([_mapo]));
    await tester.pumpAndSettle();
    expect(find.byType(LocationListItem), findsNothing);
    expect(find.byKey(_moreKey), findsNothing);
  });

  testWidgets('더보기 연속 탭과 실패 후 재시도에서 첫 페이지를 보존하고 실패한 페이지만 다시 받는다', (
    tester,
  ) async {
    final pages = <int>[];
    final failed = Completer<VenueSearchPage>();
    await _open(tester, (_, page) {
      pages.add(page);
      if (page == 1) return Future.value(_page([_mapo], total: 2, more: true));
      if (pages.length == 2) return failed.future;
      return Future.value(_page([_jongno], total: 2));
    });
    await _submit(tester, '라이브홀');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(_moreKey));
    await tester.tap(find.byKey(_moreKey));
    expect(pages, [1, 2]);
    failed.completeError(StateError('test network'));
    await tester.pumpAndSettle();
    expect(find.text(_mapo.address), findsOneWidget);
    await tester.tap(find.byKey(_retryKey));
    await tester.pumpAndSettle();

    expect(pages, [1, 2, 2]);
    expect(find.text(_mapo.address), findsOneWidget);
    expect(find.text(_jongno.address), findsOneWidget);
    expect(find.byKey(_moreKey), findsNothing);
  });

  testWidgets('빈 검색 결과에서 이전 행과 더보기를 지우고 새 검색을 받을 수 있다', (tester) async {
    await _open(tester, (query, _) async {
      return query == '라이브홀' ? _page([_mapo], total: 2, more: true) : _page([]);
    });
    await _submit(tester, '라이브홀');
    await tester.pumpAndSettle();
    expect(find.byKey(_moreKey), findsOneWidget);
    await _submit(tester, '없는 장소');
    await tester.pumpAndSettle();
    expect(find.byType(LocationListItem), findsNothing);
    expect(find.byKey(_moreKey), findsNothing);
    expect(find.byKey(_retryKey), findsNothing);
    await _submit(tester, '라이브홀');
    await tester.pumpAndSettle();
    expect(find.text(_mapo.address), findsOneWidget);
  });
}
