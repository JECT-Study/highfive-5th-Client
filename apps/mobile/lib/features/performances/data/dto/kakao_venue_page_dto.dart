import '../../models/concert_venue.dart';

/// 카카오 places.keywordSearch의 결과와 페이지 정보를 공연장 모델로 변환한다.
class KakaoVenuePageDto {
  const KakaoVenuePageDto(this.message);

  final Map<String, dynamic> message;

  VenueSearchPage toModel() {
    if (message['status'] == 'ZERO_RESULT') {
      return const VenueSearchPage(items: [], totalCount: 0, hasNext: false);
    }
    if (message['status'] != 'OK') {
      throw const FormatException('카카오 장소 검색 실패');
    }

    final rows = message['items'] as List;
    return VenueSearchPage(
      items: [
        for (final row in rows.cast<Map<String, dynamic>>())
          ConcertVenue(
            name: row['place_name'] as String,
            address: switch (row['road_address_name']) {
              final String road when road.isNotEmpty => road,
              _ => row['address_name'] as String,
            },
            latitude: double.tryParse(row['y'] as String? ?? ''),
            longitude: double.tryParse(row['x'] as String? ?? ''),
          ),
      ],
      totalCount: message['totalCount'] as int,
      hasNext: message['hasNext'] as bool,
    );
  }
}
