import '../../models/concert_venue.dart';
import '../dto/kakao_venue_page_dto.dart';

/// 한 검색 화면에서 일반 장소와 공연장 검색을 합친다.
class KakaoVenueSearchRepository {
  KakaoVenueSearchRepository(this._search);

  final Future<KakaoVenuePageDto> Function(String query, int page) _search;
  var _results = _SearchResults();

  Future<VenueSearchPage> search(String query, int page) async {
    // 이전 검색이 늦게 끝나도 새 검색의 중복 제거 목록을 건드리지 않는다.
    if (page == 1) _results = _SearchResults();
    final results = _results;
    final primary = _search(query, page);
    final extra = page == 1 && !query.contains('공연장') ? _venues(query) : null;
    final original = await primary;
    // SDK 초기화 시간은 제외하고, 일반 결과가 준비된 뒤에만 대기를 제한한다.
    final venues = await extra?.timeout(
      const Duration(seconds: 1),
      onTimeout: () => const [],
    );
    return results.merge(original, venues ?? const []);
  }

  Future<List<KakaoVenueHit>> _venues(String query) async {
    try {
      final page = await _search('$query 공연장', 1);
      return page.items.where((item) => item.isVenue).toList();
    } catch (_) {
      // 보조 검색의 네트워크·SDK·응답 오류는 일반 검색을 막지 않는다.
      return const [];
    }
  }
}

class _SearchResults {
  final _seen = <Object>{};
  bool _mixed = false;

  VenueSearchPage merge(KakaoVenuePageDto original, List<KakaoVenueHit> extra) {
    final venues = <ConcertVenue>[];
    final others = <ConcertVenue>[];
    for (final hit in original.items) {
      if (!_seen.add(_key(hit))) continue;
      (hit.isVenue ? venues : others).add(hit.venue);
    }
    for (final hit in extra) {
      if (!_seen.add(_key(hit))) continue;
      venues.add(hit.venue);
      _mixed = true;
    }
    return VenueSearchPage(
      items: [...venues, ...others],
      // 두 검색의 전체 건수는 중복될 수 있어 합친 경우 실제 고유 건수를 센다.
      totalCount: _mixed || !original.hasNext
          ? _seen.length
          : original.totalCount,
      hasNext: original.hasNext,
    );
  }

  Object _key(KakaoVenueHit hit) {
    final id = hit.id;
    if (id != null && id.isNotEmpty) return id;
    final venue = hit.venue;
    return (venue.name, venue.address, venue.latitude, venue.longitude);
  }
}
