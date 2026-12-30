import 'package:json_annotation/json_annotation.dart';

import '../../models/concert_schedule.dart';
import '../../models/schedule_draft.dart';
import '../../models/schedule_place.dart';

part 'schedule_dto.g.dart';

/// `POST /api/v1/concerts/{concertId}/schedules`·`PUT /api/v1/schedules/{scheduleId}` 본문
/// (docs/api/concert-schedule.md). 수정도 전체 교체라 안 보낸(null) 시간·장소·메모는 지워진다.
@JsonSerializable(createFactory: false)
class ScheduleWriteRequestDto {
  const ScheduleWriteRequestDto({
    required this.title,
    required this.kind,
    required this.date,
    required this.visibility,
    this.bandIds,
    this.startTime,
    this.endTime,
    this.place,
    this.description,
  });

  /// 입력값을 본문으로 바꾼다. 필수 항목은 [ScheduleDraft.canSubmit]이 확인한 뒤에만 부른다.
  factory ScheduleWriteRequestDto.of(ScheduleDraft draft) {
    String? text(String value) => value.trim().isEmpty ? null : value.trim();
    final visibility = draft.visibility!;
    final startTime = draft.startTime;
    return ScheduleWriteRequestDto(
      title: draft.title.trim(),
      kind: draft.type!.code,
      date: _dateText(draft.date!),
      visibility: visibility.code,
      // 전체 공개면 서버가 내 참여 밴드 전부로 채운다.
      bandIds: visibility == ScheduleVisibility.team
          ? (draft.bandIds.toList()..sort())
          : null,
      startTime: startTime == null ? null : _timeText(startTime),
      endTime: switch ((startTime, draft.endTime)) {
        (_?, final end?) => _timeText(end),
        _ => null,
      },
      place: text(draft.storedPlace),
      description: text(draft.memo),
    );
  }

  final String title;
  final String kind;

  /// `2026-12-05`.
  final String date;
  final String visibility;
  final List<int>? bandIds;

  /// `14:00:00`.
  final String? startTime;
  final String? endTime;
  final String? place;
  final String? description;

  Map<String, dynamic> toJson() => _$ScheduleWriteRequestDtoToJson(this);
}

/// 등록 응답의 `data`.
@JsonSerializable(createToJson: false)
class ScheduleCreateResponseDto {
  const ScheduleCreateResponseDto({required this.scheduleId});

  factory ScheduleCreateResponseDto.fromJson(Map<String, dynamic> json) =>
      _$ScheduleCreateResponseDtoFromJson(json);

  final int scheduleId;
}

/// `GET /api/v1/concerts/{concertId}/schedules` 응답의 `data`. 공연 날짜는 공연 정보에서 읽어 여기서는 쓰지 않는다.
@JsonSerializable(createToJson: false)
class ScheduleMonthResponseDto {
  const ScheduleMonthResponseDto({this.schedules = const []});

  factory ScheduleMonthResponseDto.fromJson(Map<String, dynamic> json) =>
      _$ScheduleMonthResponseDtoFromJson(json);

  final List<ScheduleResponseDto> schedules;
}

/// 일정 한 건. 월간 조회의 항목과 `GET /api/v1/schedules/{scheduleId}`의 `data`가 같은 모양이다.
@JsonSerializable(createToJson: false)
class ScheduleResponseDto {
  const ScheduleResponseDto({
    required this.scheduleId,
    required this.title,
    required this.kind,
    required this.date,
    required this.visibility,
    this.startTime,
    this.endTime,
    this.place,
    this.description,
    this.bands = const [],
    this.author,
    this.isMine = false,
  });

  factory ScheduleResponseDto.fromJson(Map<String, dynamic> json) =>
      _$ScheduleResponseDtoFromJson(json);

  final int scheduleId;
  final String title;
  final String kind;
  final String date;
  final String visibility;
  final String? startTime;
  final String? endTime;
  final String? place;
  final String? description;

  /// 우리 팀 공개면 고른 밴드, 전체 공개면 서버가 채운 등록한 사람의 참여 밴드 전부.
  final List<ScheduleBandDto> bands;
  final ScheduleAuthorDto? author;
  final bool isMine;

  /// 모르는 유형은 기타, 모르는 공개 범위는 전체로 본다. 날짜를 읽지 못하면 [FormatException].
  ConcertSchedule toModel(int concertId) {
    final visibility =
        ScheduleVisibility.values
            .where((value) => value.code == this.visibility)
            .firstOrNull ??
        ScheduleVisibility.all;
    final bands = [for (final band in this.bands) band.toModel()];
    final startTime = _parseTime(this.startTime);
    String? text(String? value) =>
        value == null || value.trim().isEmpty ? null : value.trim();
    return ConcertSchedule(
      scheduleId: scheduleId,
      concertId: concertId,
      title: title,
      type:
          ScheduleType.values
              .where((value) => value.code == kind)
              .firstOrNull ??
          ScheduleType.etc,
      date: _parseDate(date),
      startTime: startTime,
      endTime: startTime == null ? null : _parseTime(endTime),
      visibility: visibility,
      bands: visibility == ScheduleVisibility.team ? bands : const [],
      authorName: text(author?.nickname) ?? '알 수 없음',
      authorBands: bands,
      authorImageUrl: text(author?.profileImageUrl),
      isMine: isMine,
      place: text(place),
      selectedPlace: SchedulePlace.fromStoredText(place?.trim()),
      memo: text(description),
    );
  }
}

@JsonSerializable(createToJson: false)
class ScheduleBandDto {
  const ScheduleBandDto({required this.bandId, required this.bandName});

  factory ScheduleBandDto.fromJson(Map<String, dynamic> json) =>
      _$ScheduleBandDtoFromJson(json);

  final int bandId;
  final String bandName;

  ScheduleBand toModel() => ScheduleBand(bandId: bandId, name: bandName);
}

@JsonSerializable(createToJson: false)
class ScheduleAuthorDto {
  const ScheduleAuthorDto({this.nickname, this.profileImageUrl});

  factory ScheduleAuthorDto.fromJson(Map<String, dynamic> json) =>
      _$ScheduleAuthorDtoFromJson(json);

  final String? nickname;
  final String? profileImageUrl;
}

/// 월간 조회의 `yearMonth` (`2026-12`).
String scheduleYearMonth(DateTime month) =>
    '${month.year.toString().padLeft(4, '0')}-${_two(month.month)}';

String _dateText(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${_two(date.month)}-${_two(date.day)}';

String _timeText(ScheduleTime time) =>
    '${_two(time.hour)}:${_two(time.minute)}:00';

String _two(int value) => value.toString().padLeft(2, '0');

DateTime _parseDate(String text) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
  if (match == null) throw FormatException('일정 날짜 형식이 올바르지 않습니다.', text);
  return DateTime(
    int.parse(match[1]!),
    int.parse(match[2]!),
    int.parse(match[3]!),
  );
}

/// `14:00:00`·`14:00`. 없거나 읽지 못하면 null (시간은 선택 항목이다).
ScheduleTime? _parseTime(String? text) {
  final match = RegExp(r'^(\d{2}):(\d{2})').firstMatch(text ?? '');
  if (match == null) return null;
  final hour = int.parse(match[1]!);
  final minute = int.parse(match[2]!);
  if (hour > 23 || minute > 59) return null;
  return ScheduleTime(hour, minute);
}
