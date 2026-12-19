import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/data/dto/kakao_venue_page_dto.dart';
import 'package:highfive/features/performances/data/repositories/kakao_venue_search_repository.dart';

Map<String, dynamic> _place(
  String name, {
  String? id,
  bool stage = false,
  String address = '서울 마포구',
}) => {
  'id': id,
  'place_name': name,
  'address_name': address,
  'category_name': stage ? '문화시설 > 공연장,연극극장' : '음식점 > 라이브카페',
};

KakaoVenuePageDto _page(List<Map<String, dynamic>> rows, {bool more = false}) =>
    KakaoVenuePageDto({
      'status': 'OK',
      'items': rows,
      'totalCount': more ? 45 : rows.length,
      'hasNext': more,
    });

void main() {
  final stage = _place('롤링홀', id: '1', stage: true);
  final cafe = _place('라이브카페', id: '2');

  test('두 검색을 동시에 시작해 공연장을 먼저 표시하고 더보기는 원래 검색의 남은 장소만 추가한다', () async {
    final calls = <(String, int)>[];
    final initial = Completer<KakaoVenuePageDto>();
    final repository = KakaoVenueSearchRepository((query, page) async {
      calls.add((query, page));
      if (page == 2) return _page([_place('같은 공연장의 별칭', id: '3'), _place('역')]);
      if (query == '홍대') return initial.future;
      return _page([
        _place('무신사 개러지', id: '3', stage: true),
        stage,
        _place('추가 검색에 섞인 카페'),
      ], more: true);
    });

    final pending = repository.search('홍대', 1);
    expect(calls, [('홍대', 1), ('홍대 공연장', 1)]);
    initial.complete(_page([cafe, stage, _place('학교')], more: true));
    final first = await pending;
    expect(first.items.map((item) => item.name), [
      '롤링홀',
      '무신사 개러지',
      '라이브카페',
      '학교',
    ]);
    expect(first.totalCount, 4);
    expect(first.hasNext, isTrue);
    final next = await repository.search('홍대', 2);
    expect(calls, [('홍대', 1), ('홍대 공연장', 1), ('홍대', 2)]);
    expect(next.items.single.name, '역');
    expect(next.totalCount, 5);
    expect(next.hasNext, isFalse);
  });

  test('공연장을 직접 입력하면 추가 검색 없이 같은 이름의 다른 지점을 유지한다', () async {
    final calls = <String>[];
    final repository = KakaoVenueSearchRepository((query, page) async {
      calls.add(query);
      return _page([_place('홀'), _place('홀'), _place('홀', address: '서울 종로구')]);
    });
    final result = await repository.search('홍대 공연장', 1);
    expect(calls, ['홍대 공연장']);
    expect(result.totalCount, 2);
    expect(result.items.map((item) => item.address), ['서울 마포구', '서울 종로구']);
  });

  test('일반 결과가 비어도 공연장을 보여주며 보조 검색의 다음 페이지는 요청하지 않는다', () async {
    final repository = KakaoVenueSearchRepository(
      (query, page) async => query == '홍대'
          ? KakaoVenuePageDto({'status': 'ZERO_RESULT'})
          : _page([stage], more: true),
    );
    final result = await repository.search('홍대', 1);
    expect(result.items.single.name, '롤링홀');
    expect(result.totalCount, 1);
    expect(result.hasNext, isFalse);
  });

  test('보조 검색 오류는 일반 검색을 보존하고 일반 검색 오류는 재시도할 수 있도록 전달한다', () async {
    final repository = KakaoVenueSearchRepository(
      (query, page) async => query == '홍대'
          ? _page([cafe], more: true)
          : KakaoVenuePageDto({'status': 'ERROR'}),
    );
    final result = await repository.search('홍대', 1);
    expect(result.items.single.name, '라이브카페');
    expect(result.totalCount, 45);
    expect(result.hasNext, isTrue);
    await expectLater(repository.search('합정', 1), throwsFormatException);
  });

  test('느린 보조 검색을 기다리느라 일반 결과를 계속 가리지 않는다', () {
    fakeAsync((clock) {
      final extra = Completer<KakaoVenuePageDto>();
      final repository = KakaoVenueSearchRepository(
        (query, page) async => query == '홍대' ? _page([cafe]) : extra.future,
      );
      final shown = <String>[];
      repository
          .search('홍대', 1)
          .then((result) => shown.addAll(result.items.map((e) => e.name)));
      clock.elapse(const Duration(seconds: 1));
      expect(shown, ['라이브카페']);
      extra.complete(_page([stage]));
      clock.flushMicrotasks();
      expect(shown, ['라이브카페']);
    });
  });

  test('이전 검색의 늦은 응답이 새 검색의 다음 페이지에서 같은 장소를 누락시키지 않는다', () async {
    final old = Completer<KakaoVenuePageDto>();
    final repository = KakaoVenueSearchRepository((query, page) async {
      if (query == '홍대 공연장') return old.future;
      if (query == '합정 공연장') return _page([]);
      return page == 1 ? _page([cafe], more: true) : _page([stage]);
    });
    final pending = repository.search('홍대', 1);
    await repository.search('합정', 1);
    old.complete(_page([stage]));
    await pending;
    final next = await repository.search('합정', 2);
    expect(next.items.single.name, '롤링홀');
  });
}
