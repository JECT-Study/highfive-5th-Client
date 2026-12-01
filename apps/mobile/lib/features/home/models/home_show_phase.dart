/// 공연의 한국 현지 날짜와 주입된 시각만 사용한다. 기기 시간대는 사용하지 않는다.
enum HomeShowPhase {
  beforeSales,
  selling,
  dayOpen,
  dayClosed;

  static HomeShowPhase at({
    required DateTime now,
    required DateTime salesStart,
    required DateTime showStart,
    required bool onsiteOpen,
  }) {
    final localNow = now.toUtc().add(const Duration(hours: 9));
    final localShow = showStart.toUtc().add(const Duration(hours: 9));
    final showDate = DateTime.utc(
      localShow.year,
      localShow.month,
      localShow.day,
    );
    final today = DateTime.utc(localNow.year, localNow.month, localNow.day);
    if (today.isAfter(showDate)) return dayClosed;
    if (!today.isBefore(showDate)) {
      return onsiteOpen ? dayOpen : dayClosed;
    }
    return now.isBefore(salesStart) ? beforeSales : selling;
  }
}
