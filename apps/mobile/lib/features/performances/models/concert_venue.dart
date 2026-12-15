/// 서버와 지도에서 위도·경도를 항상 한 쌍으로 사용한다.
typedef VenueCoordinates = ({double latitude, double longitude});

VenueCoordinates? venueCoordinates(double? latitude, double? longitude) {
  if (latitude == null ||
      !latitude.isFinite ||
      latitude.abs() > 90 ||
      longitude == null ||
      !longitude.isFinite ||
      longitude.abs() > 180) {
    return null;
  }
  return (latitude: latitude, longitude: longitude);
}

/// 저장 시 서버가 소수 7자리로 반올림한다. 경계의 부동소수점 오차도 허용한다.
bool sameVenueCoordinates(VenueCoordinates? a, VenueCoordinates? b) {
  if (a == null || b == null) return a == b;
  const tolerance = 0.00000005 + 1e-13;
  return (a.latitude - b.latitude).abs() <= tolerance &&
      (a.longitude - b.longitude).abs() <= tolerance;
}

class ConcertVenue {
  const ConcertVenue({
    required this.name,
    required this.address,
    this.latitude,
    this.longitude,
    this.region,
  });

  static const nameMaxLength = 100;
  static const addressMaxLength = 200;

  final String name;
  final String address;
  final double? latitude;
  final double? longitude;
  final String? region;

  VenueCoordinates? get coordinates => venueCoordinates(latitude, longitude);

  /// 주소 첫 단어와 서버 시·도 이름을 같은 약칭으로 맞춘다. 서버에 없는 코드는 만들지 않는다.
  ConcertVenue withRegionFrom(Map<String, String> namesByCode) {
    final province = _province(address.trim().split(RegExp(r'\s+')).first);
    if (province.isEmpty) return this;
    for (final entry in namesByCode.entries) {
      if (_province(entry.value.trim()) == province) {
        return ConcertVenue(
          name: name,
          address: address,
          latitude: latitude,
          longitude: longitude,
          region: entry.key,
        );
      }
    }
    return this;
  }

  static String _province(String name) => switch (name) {
    '충청북도' => '충북',
    '충청남도' => '충남',
    '전라북도' => '전북',
    '전라남도' => '전남',
    '경상북도' => '경북',
    '경상남도' => '경남',
    _ => name.replaceFirst(RegExp(r'(특별자치도|특별자치시|특별시|광역시|도)$'), ''),
  };

  /// 공연 생성 API는 기본 주소와 상세 주소를 하나의 address 필드로 받는다.
  ConcertVenue withAddressDetail(String detail) {
    final parts = [address.trim(), detail.trim()];
    return ConcertVenue(
      name: name,
      address: parts.where((part) => part.isNotEmpty).join(' '),
      latitude: latitude,
      longitude: longitude,
      region: region,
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
