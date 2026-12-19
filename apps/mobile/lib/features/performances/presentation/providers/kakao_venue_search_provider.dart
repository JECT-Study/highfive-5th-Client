import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/kakao_venue_search_repository.dart';
import '../../data/services/kakao_venue_search.dart';
import '../../models/concert_venue.dart';

/// 각 화면이 생성하고 직접 닫는 WebView 검색 세션의 팩토리.
final kakaoVenueSearchFactoryProvider = Provider(
  (ref) => KakaoVenueSearchService.new,
);

VenueSearch createVenueSearch(KakaoVenueSearchService session) =>
    KakaoVenueSearchRepository(session.search).search;
