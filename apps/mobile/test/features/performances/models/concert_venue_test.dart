import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/models/concert_venue.dart';

void main() {
  test('카카오 주소 첫 단어를 지역 목록과 대조해 서버가 준 코드만 쓴다', () {
    const regions = {
      'SEOUL': '서울',
      'G1': '경기도',
      'J1': '전북',
      'C1': '충청남도',
      'B1': '부산광역시',
    };
    for (final (address, code) in [
      ('서울특별시 마포구', 'SEOUL'),
      ('서울 마포구', 'SEOUL'),
      ('경기 광주시', 'G1'),
      ('전북특별자치도 전주시', 'J1'),
      ('충남 천안시', 'C1'),
      ('부산 해운대구', 'B1'),
      ('광주광역시 남구', null),
      ('', null),
    ]) {
      final venue = ConcertVenue(name: '공연장', address: address);
      expect(venue.withRegionFrom(regions).region, code, reason: address);
      expect(venue.withRegionFrom(const {}).region, isNull);
    }
  });
}
