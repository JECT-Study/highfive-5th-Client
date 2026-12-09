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
