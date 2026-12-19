/// 공연 상세에서 가져온 관객용 미리보기 정보. 입력하지 않은 값은 비워 둔다.
class TicketPreviewConcert {
  const TicketPreviewConcert({
    this.posterImageUrl,
    this.address,
    this.coordinates,
    this.endTime,
    this.genres = const [],
  });

  final String? posterImageUrl;
  final String? address;
  final ({double latitude, double longitude})? coordinates;
  final String? endTime;
  final List<String> genres;
}

/// 공연 라인업 조회가 제공하는 팀과 최대 세 곡의 셋리스트 미리보기.
class TicketPreviewBand {
  const TicketPreviewBand({
    required this.name,
    this.order,
    this.memberCount,
    this.imageUrl,
    this.genres = const [],
    this.setlistPreview = const [],
    required this.setlistTotalCount,
  });

  final String name;
  final int? order;
  final int? memberCount;
  final String? imageUrl;
  final List<String> genres;
  final List<String> setlistPreview;
  final int setlistTotalCount;
}
