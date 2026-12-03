import '../../models/concert_schedule.dart';

// 일정 화면들이 함께 쓰는 날짜·시간·팀 글자.

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

/// `수`.
String weekdayLabel(DateTime date) => _weekdays[date.weekday - 1];

String _two(int value) => value.toString().padLeft(2, '0');

/// `2026.10.28 (수)` (Figma 일정등록 날짜 칸·상세 날짜).
String dateLabel(DateTime date) =>
    '${date.year}.${_two(date.month)}.${_two(date.day)} (${weekdayLabel(date)})';

/// `10.28(수)` (Figma 삭제 확인 시트).
String monthDayLabel(DateTime date) =>
    '${_two(date.month)}.${_two(date.day)}(${weekdayLabel(date)})';

/// `2026년 10월 2일` (Figma 상세의 등록 날짜).
String longDateLabel(DateTime date) =>
    '${date.year}년 ${date.month}월 ${date.day}일';

/// `14:00 ~ 17:00`, 끝이 없으면 `14:00`. 시간이 없으면 null.
String? timeRangeLabel(ScheduleTime? start, ScheduleTime? end) =>
    switch ((start, end)) {
      (final start?, final end?) => '${start.label} ~ ${end.label}',
      (final start?, null) => start.label,
      _ => null,
    };

/// 팀 태그 글자. 두 팀이면 `소음공장·오프비트`.
String bandNames(List<ScheduleBand> bands) =>
    bands.map((band) => band.name).join('·');
