import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/data/dto/kakao_venue_page_dto.dart';

void main() {
  test('도로명 주소를 우선 표시하고 경도 x와 위도 y, 페이지 정보를 보존한다', () {
    final page = KakaoVenuePageDto({
      'status': 'OK',
      'items': [
        {
          'id': '123',
          'category_name': '문화,예술 > 문화시설 > 공연장,연극극장',
          'place_name': '공연장',
          'address_name': '마포구 지번',
          'road_address_name': '마포구 도로명',
          'x': '126.92',
          'y': '37.54',
        },
        {
          'place_name': '다른 장소',
          'address_name': '다른 지번',
          'road_address_name': '',
        },
      ],
      'totalCount': 20,
      'hasNext': true,
    });

    expect(page.items.first.id, '123');
    expect(page.items.first.isVenue, isTrue);
    expect(page.items.first.venue.address, '마포구 도로명');
    expect(page.items.first.venue.latitude, 37.54);
    expect(page.items.first.venue.longitude, 126.92);
    expect(page.items.last.isVenue, isFalse);
    expect(page.items.last.venue.address, '다른 지번');
    expect(page.items.last.venue.latitude, isNull);
    expect(page.totalCount, 20);
    expect(page.hasNext, isTrue);
  });

  test('결과 없음과 카카오 서비스 오류를 구분한다', () {
    final page = KakaoVenuePageDto({'status': 'ZERO_RESULT'});
    expect(page.items, isEmpty);
    expect(page.hasNext, isFalse);
    expect(page.totalCount, 0);
    expect(() => KakaoVenuePageDto({'status': 'ERROR'}), throwsFormatException);
  });
}
