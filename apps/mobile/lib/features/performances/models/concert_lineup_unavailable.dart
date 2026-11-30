/// 라인업 조회 미연동. 서버가 공연의 삭제나 접근 거부를 알린 것이 아니다.
class ConcertLineupUnavailable implements Exception {
  const ConcertLineupUnavailable();
}
