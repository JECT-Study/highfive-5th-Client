class ConcertVenue {
  const ConcertVenue({
    required this.name,
    required this.address,
    this.latitude,
    this.longitude,
  });

  static const nameMaxLength = 100;
  static const addressMaxLength = 200;

  final String name;
  final String address;
  final double? latitude;
  final double? longitude;

  /// 공연 생성 API는 기본 주소와 상세 주소를 하나의 address 필드로 받는다.
  ConcertVenue withAddressDetail(String detail) {
    final parts = [address.trim(), detail.trim()];
    return ConcertVenue(
      name: name,
      address: parts.where((part) => part.isNotEmpty).join(' '),
      latitude: latitude,
      longitude: longitude,
    );
  }
}

class VenueSearchPage {
  const VenueSearchPage({
    required this.items,
    required this.totalCount,
    required this.hasNext,
  });

  final List<ConcertVenue> items;
  final int totalCount;
  final bool hasNext;
}

typedef VenueSearch = Future<VenueSearchPage> Function(String query, int page);
