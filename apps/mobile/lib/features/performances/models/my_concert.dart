import 'package:freezed_annotation/freezed_annotation.dart';

import 'concert_status.dart';

part 'my_concert.freezed.dart';

enum MyConcertType {
  ongoing('ONGOING'),
  past('PAST');

  const MyConcertType(this.code);
  final String code;
}

/// 마이페이지 내 공연·공연 이력 카드. 날짜·시간은 서버의 LocalDate·LocalTime이다.
@freezed
abstract class MyConcert with _$MyConcert {
  const factory MyConcert({
    required int concertId,
    required String title,
    required ConcertStatus status,
    required String? performDate,
    required String? startTime,

    /// 서버가 내려준 공연 장소(place). 미정이면 null이다.
    required String? area,

    /// 내 소속 밴드가 이 공연을 주최하는지 나타낸다.
    required bool isHost,
    required String? posterImageUrl,
  }) = _MyConcert;
}
