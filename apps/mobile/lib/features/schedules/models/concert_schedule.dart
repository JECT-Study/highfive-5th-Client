import 'schedule_place.dart';

/// 일정 유형 (Figma `일정등록` 유형 칩). [code]는 서버 `kind` 값이다 (docs/api/concert-schedule.md).
enum ScheduleType {
  practice('PRACTICE', '합주'),
  rehearsal('REHEARSAL', '리허설'),
  meeting('MEETING', '회의'),
  etc('ETC', '기타');

  const ScheduleType(this.code, this.label);

  final String code;
  final String label;
}

/// 공개 범위. 전체 = 공연에 참여한 모든 팀, 팀 = 고른 우리 팀에게만.
enum ScheduleVisibility {
  all('ALL', '전체 참여 팀', '전체 참여'),
  team('TEAM', '우리 팀만', '우리 팀');

  const ScheduleVisibility(this.code, this.label, this.tag);

  final String code;

  /// 폼 버튼 글자.
  final String label;

  /// 상세 화면 태그 글자.
  final String tag;
}

/// 하루 안의 시각 (시·분). 서버 `LocalTime`처럼 시간대가 없다.
class ScheduleTime implements Comparable<ScheduleTime> {
  const ScheduleTime(this.hour, this.minute)
    : assert(hour >= 0 && hour < 24),
      assert(minute >= 0 && minute < 60);

  final int hour;
  final int minute;

  int get _minutes => hour * 60 + minute;

  /// `19:00`.
  String get label =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  /// `18시`, 분이 있으면 `18시 30분` (QA 일정 탭의 공연 날 카드).
  String get hourLabel => minute == 0 ? '$hour시' : '$hour시 $minute분';

  @override
  int compareTo(ScheduleTime other) => _minutes.compareTo(other._minutes);

  bool isAfter(ScheduleTime other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) =>
      other is ScheduleTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() => label;
}

/// 일정에 붙는 밴드 (공개 대상·등록한 사람의 팀).
class ScheduleBand {
  const ScheduleBand({required this.bandId, required this.name});

  final int bandId;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is ScheduleBand && other.bandId == bandId && other.name == name;

  @override
  int get hashCode => Object.hash(bandId, name);
}

/// 공연 일정 한 건 (Figma `일정` 상세 1742:17390).
class ConcertSchedule {
  const ConcertSchedule({
    required this.scheduleId,
    required this.concertId,
    required this.title,
    required this.type,
    required this.date,
    required this.visibility,
    required this.authorName,
    required this.isMine,
    this.authorImageUrl,
    this.startTime,
    this.endTime,
    this.bands = const [],
    this.authorBands = const [],
    this.place,
    this.selectedPlace,
    this.memo,
  });

  final int scheduleId;
  final int concertId;
  final String title;
  final ScheduleType type;

  /// 날짜만 쓴다 (시각은 0시).
  final DateTime date;

  /// 시작·끝 시각. 시간은 선택 항목이라 없을 수 있고, 끝만 있지는 않다.
  final ScheduleTime? startTime;
  final ScheduleTime? endTime;
  final ScheduleVisibility visibility;

  /// [ScheduleVisibility.team]일 때 보이는 팀. 전체 공개면 비어 있다.
  final List<ScheduleBand> bands;

  /// 등록한 사람의 닉네임과 이 공연에서의 팀.
  final String authorName;
  final List<ScheduleBand> authorBands;

  /// 등록한 사람의 프로필 사진. 없으면 상세는 회색 원을 보인다.
  final String? authorImageUrl;

  /// 내가 등록한 일정. 수정·삭제는 등록한 본인만 한다.
  final bool isMine;

  /// 장소 (예: 홍대 합주실 A룸). 선택 항목이다. 서버에 주소 칸이 따로 없다.
  final String? place;
  final SchedulePlace? selectedPlace;
  final String? memo;

  ConcertSchedule copyWith({
    String? title,
    ScheduleType? type,
    DateTime? date,
    ScheduleTime? Function()? startTime,
    ScheduleTime? Function()? endTime,
    ScheduleVisibility? visibility,
    List<ScheduleBand>? bands,
    String? Function()? place,
    SchedulePlace? Function()? selectedPlace,
    String? Function()? memo,
  }) => ConcertSchedule(
    scheduleId: scheduleId,
    concertId: concertId,
    title: title ?? this.title,
    type: type ?? this.type,
    date: date ?? this.date,
    startTime: startTime == null ? this.startTime : startTime(),
    endTime: endTime == null ? this.endTime : endTime(),
    visibility: visibility ?? this.visibility,
    bands: bands ?? this.bands,
    authorName: authorName,
    authorBands: authorBands,
    authorImageUrl: authorImageUrl,
    isMine: isMine,
    place: place == null ? this.place : place(),
    selectedPlace: selectedPlace == null
        ? (place == null ? this.selectedPlace : null)
        : selectedPlace(),
    memo: memo == null ? this.memo : memo(),
  );
}
