import '../../models/concert_venue.dart';

/// 검색에만 쓰는 카카오 식별자와 분류는 공연 저장 모델로 넘기지 않는다.
typedef KakaoVenueHit = ({String? id, bool isVenue, ConcertVenue venue});

class KakaoVenuePageDto {
  const KakaoVenuePageDto._(this.items, this.totalCount, this.hasNext);

  factory KakaoVenuePageDto(Map<String, dynamic> message) {
    if (message['status'] == 'ZERO_RESULT') {
      return const KakaoVenuePageDto._([], 0, false);
    }
    if (message['status'] != 'OK') {
      throw const FormatException('카카오 장소 검색 실패');
    }

    final rows = message['items'] as List;
    return KakaoVenuePageDto._(
      [
        for (final row in rows.cast<Map<String, dynamic>>())
          (
            id: row['id']?.toString(),
            isVenue: (row['category_name'] as String? ?? '').contains('공연장'),
            venue: ConcertVenue(
              name: row['place_name'] as String,
              address: switch (row['road_address_name']) {
                final String road when road.isNotEmpty => road,
                _ => row['address_name'] as String,
              },
              latitude: double.tryParse(row['y'] as String? ?? ''),
              longitude: double.tryParse(row['x'] as String? ?? ''),
            ),
          ),
      ],
      message['totalCount'] as int,
      message['hasNext'] as bool,
    );
  }

  final List<KakaoVenueHit> items;
  final int totalCount;
  final bool hasNext;
}
