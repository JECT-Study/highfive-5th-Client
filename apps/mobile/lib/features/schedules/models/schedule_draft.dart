import 'concert_schedule.dart';
import 'schedule_place.dart';

/// 일정 등록·수정 폼의 입력값 (Figma `일정등록` 1372:5913).
///
/// 필수: 이름·유형·날짜·시작과 끝 시간(QA `날짜 / 시간*`)·공개 범위, 우리 팀 공개면 팀 하나 이상. 선택: 장소·메모.
/// 필수 항목이 비면 [canSubmit]이 false라 저장 버튼이 눌리지 않는다 (명세: 필수 누락 시 저장 불가).
/// 길이 제한: 이름은 Figma·공연 정보 입력과 같은 50(서버 100), 장소·메모는 서버와 같은 200 (docs/api/concert-schedule.md).
class ScheduleDraft {
  const ScheduleDraft({
    this.title = '',
    this.type,
    this.date,
    this.startTime,
    this.endTime,
    this.visibility,
    this.bandIds = const {},
    this.place = '',
    this.selectedPlace,
    this.memo = '',
  });

  /// 수정 화면의 처음 값.
  factory ScheduleDraft.of(ConcertSchedule schedule) => ScheduleDraft(
    title: schedule.title,
    type: schedule.type,
    date: schedule.date,
    startTime: schedule.startTime,
    endTime: schedule.endTime,
    visibility: schedule.visibility,
    bandIds: {for (final band in schedule.bands) band.bandId},
    place: schedule.selectedPlace?.name ?? schedule.place ?? '',
    selectedPlace: schedule.selectedPlace,
    memo: schedule.memo ?? '',
  );

  static const titleMaxLength = 50;
  static const placeMaxLength = SchedulePlace.maxStoredLength;

  /// Figma 메모 글자 수 `1/200`.
  static const memoMaxLength = 200;

  final String title;
  final ScheduleType? type;
  final DateTime? date;
  final ScheduleTime? startTime;
  final ScheduleTime? endTime;
  final ScheduleVisibility? visibility;

  /// 우리 팀 공개일 때 보일 내 팀. 두 팀에 속하면 둘 다 고를 수 있다.
  final Set<int> bandIds;
  final String place;
  final SchedulePlace? selectedPlace;
  String get storedPlace => selectedPlace?.toStoredText() ?? place.trim();
  final String memo;

  /// 끝 시각이 시작 시각보다 늦지 않다. 둘 중 하나라도 없으면 문제없다.
  bool get hasTimeOrderIssue => switch ((startTime, endTime)) {
    (final start?, final end?) => !end.isAfter(start),
    _ => false,
  };

  /// 끝 시각만 있다. 시작을 먼저 고르게 한다.
  bool get hasEndWithoutStart => startTime == null && endTime != null;

  /// 저장할 수 있다. 필수 항목이 다 있고 시간 순서가 맞다.
  bool get canSubmit =>
      title.trim().isNotEmpty &&
      title.trim().length <= titleMaxLength &&
      type != null &&
      date != null &&
      startTime != null &&
      endTime != null &&
      switch (visibility) {
        null => false,
        ScheduleVisibility.all => true,
        ScheduleVisibility.team => bandIds.isNotEmpty,
      } &&
      !hasTimeOrderIssue &&
      !hasEndWithoutStart &&
      storedPlace.length <= placeMaxLength &&
      (selectedPlace?.canStore ?? true) &&
      memo.trim().length <= memoMaxLength;

  ScheduleDraft copyWith({
    String? title,
    ScheduleType? type,
    DateTime? date,
    ScheduleTime? Function()? startTime,
    ScheduleTime? Function()? endTime,
    ScheduleVisibility? visibility,
    Set<int>? bandIds,
    String? place,
    SchedulePlace? Function()? selectedPlace,
    String? memo,
  }) => ScheduleDraft(
    title: title ?? this.title,
    type: type ?? this.type,
    date: date ?? this.date,
    startTime: startTime == null ? this.startTime : startTime(),
    endTime: endTime == null ? this.endTime : endTime(),
    visibility: visibility ?? this.visibility,
    bandIds: bandIds ?? this.bandIds,
    place: place ?? this.place,
    selectedPlace: selectedPlace == null
        ? (place == null ? this.selectedPlace : null)
        : selectedPlace(),
    memo: memo ?? this.memo,
  );
}
