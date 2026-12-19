import 'dart:math' as math;

import '../../bands/models/band_rules.dart' show isValidCustomName;
import 'concert_detail.dart';
import 'concert_genre.dart';
import 'concert_update.dart';
import 'concert_venue.dart';
import 'recruitment_status.dart';

/// 수정 화면의 입력칸. 오류를 어느 칸 아래에 보일지 정한다.
/// 순서는 화면(Figma `공연정보수정`)과 확인 팝업의 줄 순서와 같다.
enum ConcertEditField {
  title,
  genres,
  genreCustomName,
  performDate,
  time,
  place,
  address,
  rentalFee,
  recruitTeamCount,
}

/// 입력칸의 문제. 문구는 화면이 고른다.
enum ConcertEditIssue {
  /// 비었다.
  empty,

  /// 길이를 넘었다 (제목 30자, 장소 100자, 주소 200자).
  tooLong,

  /// 직접 입력한 장르명이 한글·영문·숫자 1~10자 형식에 맞지 않는다.
  customNameFormat,

  /// 오늘보다 이전 날짜로 바꿨다 (`CONCERT_002`).
  pastDate,

  /// 진행 중인 모집 공고 마감일보다 이르다 (`CONCERT_011`).
  beforeRecruitDeadline,

  /// `HH:mm` 형식이 아니다.
  timeFormat,

  /// 시작·종료 시간 중 하나만 있다 (`CONCERT_010`).
  timePair,

  /// 이미 합류한 팀 수보다 적다 (`CONCERT_003`).
  belowJoinedTeams,

  /// 0 이상의 정수 원이 아니다.
  rentalFeeFormat,

  /// 서버가 받지 않았다 (`COMMON_004`·`COMMON_001`). 서버 문구가 있으면 그 문구를 보인다.
  rejected,
}

/// 서버 업무 시간대 Asia/Seoul(UTC+9, 일광 절약 시간 없음)의 날짜.
/// 기기 시간대가 아니라 UTC 순간에서 계산한다. 시각은 버린다.
DateTime concertBusinessDate(DateTime instant) {
  final seoul = instant.toUtc().add(const Duration(hours: 9));
  return DateTime(seoul.year, seoul.month, seoul.day);
}

/// 수정 화면에 입력 중인 값. 상세 하나로 만들고 화면이 값을 바꾼다.
///
/// 손대지 않은 항목은 상세 값을 보존한다. 포스터를 선택하면 저장 직전 업로드한 URL로 교체한다.
/// 검증은 서버 규칙(명세 1.3)을 미리 알리는 용도이고 최종 판단은 서버가 한다.
class ConcertEditForm {
  ConcertEditForm(this.source)
    : title = source.title,
      genres = {...source.genres},
      genreCustomName = source.genres.contains(ConcertGenre.etc.code)
          ? source.genreCustomName ?? ''
          : '',
      recruitTeamCount = source.recruitTeamCount,
      performDate = source.performDate,
      timeUndecided = source.startTime == null && source.endTime == null,
      startTime = _hourMinute(source.startTime),
      endTime = _hourMinute(source.endTime),
      placeUndecided = source.place == null && source.address == null,
      place = source.place ?? '',
      address = source.address ?? '',
      rentalFeeUndecided = source.rentalFee == null,
      rentalFee = source.rentalFee?.toString() ?? '';

  static const titleMaxLength = 30;
  static const placeMaxLength = 100;
  static const addressMaxLength = 200;

  /// 서버 Integer 최대값. 대관비·모집 팀 수의 상한이다.
  static const maxInteger = 2147483647;

  /// 수정 화면을 연 상세. [ConcertUpdate.version]도 여기서 온다.
  final ConcertDetail source;

  String title;

  /// 고른 장르 코드. 기존 장르가 앞, 새로 고른 장르가 뒤에 고른 순서로 온다.
  final Set<String> genres;
  String genreCustomName;
  bool get customGenreSelected => genres.contains(ConcertGenre.etc.code);

  int recruitTeamCount;

  /// `yyyy-MM-dd`. 상세가 미정(null)이면 날짜를 고르기 전까지 null이다.
  String? performDate;

  bool timeUndecided;

  /// `HH:mm` 입력 글자.
  String startTime;
  String endTime;

  bool placeUndecided;
  String place;
  String address;
  ConcertVenue? _selection;

  /// 검색에서 확정한 장소 정보는 함께 바꾼다. 미정으로 전환하면 선택을 비운다.
  void selectVenue(ConcertVenue? venue) {
    _selection = venue;
    placeUndecided = venue == null;
    place = venue?.name ?? '';
    address = venue?.address ?? '';
  }

  // 저장돼 있던 장소명과 주소가 모두 같을 때만 기존 위치를 재사용한다.
  bool get _matchesSource =>
      place.trim() == (source.place?.trim() ?? '') &&
      address.trim() == (source.address?.trim() ?? '');

  ConcertVenue? get _matchingSelection {
    final venue = _selection;
    return venue != null &&
            place.trim() == venue.name.trim() &&
            address.trim() == venue.address.trim()
        ? venue
        : null;
  }

  VenueCoordinates? get _coordinates {
    if (placeUndecided || place.trim().isEmpty) return null;
    final selected = _matchingSelection;
    if (selected != null) return selected.coordinates;
    return _matchesSource ? source.coordinates : null;
  }

  String? get _region {
    if (placeUndecided && _placeChanged) return null;
    return _matchingSelection?.region ??
        (address.trim() == (source.address?.trim() ?? '')
            ? source.region
            : null);
  }

  bool rentalFeeUndecided;

  /// 숫자만 (쉼표 없이).
  String rentalFee;

  /// 이미 합류한 팀(주최 팀 제외)보다 적게, 1팀보다 적게 줄일 수 없다.
  int get minRecruitTeamCount =>
      math.max(1, source.recruitment?.joinedTeamCount ?? 0);

  bool get _titleChanged => title != source.title;
  bool get _genresChanged => !sameGenres(genres.toList(), source.genres);
  bool get _dateChanged => performDate != source.performDate;
  bool get _timeChanged =>
      timeUndecided != (source.startTime == null && source.endTime == null) ||
      startTime != _hourMinute(source.startTime) ||
      endTime != _hourMinute(source.endTime);
  bool get _placeChanged =>
      placeUndecided != (source.place == null && source.address == null) ||
      place != (source.place ?? '');
  bool get _addressChanged =>
      placeUndecided != (source.place == null && source.address == null) ||
      address != (source.address ?? '');
  bool get _rentalFeeChanged =>
      rentalFeeUndecided != (source.rentalFee == null) ||
      rentalFee != (source.rentalFee?.toString() ?? '');
  bool get _recruitTeamCountChanged =>
      recruitTeamCount != source.recruitTeamCount;

  /// 입력을 하나라도 바꿨는지. 닫을 때 확인 팝업을 띄울지 정한다.
  bool get isDirty =>
      _titleChanged ||
      _genresChanged ||
      (customGenreSelected &&
          genreCustomName != (source.genreCustomName ?? '')) ||
      _dateChanged ||
      _timeChanged ||
      _placeChanged ||
      _addressChanged ||
      !sameVenueCoordinates(_coordinates, source.coordinates) ||
      _region != source.region ||
      _rentalFeeChanged ||
      _recruitTeamCountChanged;

  /// 입력칸별 문제. 비어 있으면 [toUpdate]를 부를 수 있다.
  ///
  /// 기타 장르명·공고 마감일·합류 팀 수는 전체 교체 시 함께 전송하므로 항상 검사한다.
  /// 기존 공연 날짜가 지났다면 날짜를 바꿀 때만 막는다.
  Map<ConcertEditField, ConcertEditIssue> validate({required DateTime today}) {
    final issues = <ConcertEditField, ConcertEditIssue>{};
    if (_titleChanged) {
      final trimmed = title.trim();
      if (trimmed.isEmpty) {
        issues[ConcertEditField.title] = ConcertEditIssue.empty;
      } else if (trimmed.length > titleMaxLength) {
        issues[ConcertEditField.title] = ConcertEditIssue.tooLong;
      }
    }
    if (genres.isEmpty) {
      issues[ConcertEditField.genres] = ConcertEditIssue.empty;
    }
    if (customGenreSelected && !isValidCustomName(genreCustomName)) {
      issues[ConcertEditField.genreCustomName] =
          ConcertEditIssue.customNameFormat;
    }
    final date = performDate;
    final recruitment = source.recruitment;
    if (date != null) {
      if (_dateChanged && DateTime.parse(date).isBefore(today)) {
        issues[ConcertEditField.performDate] = ConcertEditIssue.pastDate;
      } else if (recruitment != null &&
          recruitment.status == RecruitmentStatus.recruiting &&
          date.compareTo(recruitment.deadline) < 0) {
        // 같은 `yyyy-MM-dd` 형식이라 문자열 순서가 날짜 순서다.
        issues[ConcertEditField.performDate] =
            ConcertEditIssue.beforeRecruitDeadline;
      }
    }
    if (_timeChanged && !timeUndecided) {
      if (startTime.isEmpty && endTime.isEmpty) {
        issues[ConcertEditField.time] = ConcertEditIssue.empty;
      } else if (startTime.isEmpty || endTime.isEmpty) {
        issues[ConcertEditField.time] = ConcertEditIssue.timePair;
      } else if (!_isHourMinute(startTime) || !_isHourMinute(endTime)) {
        issues[ConcertEditField.time] = ConcertEditIssue.timeFormat;
      }
    }
    if (_placeChanged &&
        !placeUndecided &&
        place.trim().length > placeMaxLength) {
      issues[ConcertEditField.place] = ConcertEditIssue.tooLong;
    }
    if (_addressChanged &&
        !placeUndecided &&
        address.trim().length > addressMaxLength) {
      issues[ConcertEditField.address] = ConcertEditIssue.tooLong;
    }
    if (_rentalFeeChanged && !rentalFeeUndecided) {
      if (rentalFee.isEmpty) {
        issues[ConcertEditField.rentalFee] = ConcertEditIssue.empty;
      } else if (!RegExp(r'^\d+$').hasMatch(rentalFee) ||
          (int.tryParse(rentalFee) ?? maxInteger + 1) > maxInteger) {
        issues[ConcertEditField.rentalFee] = ConcertEditIssue.rentalFeeFormat;
      }
    }
    if (recruitTeamCount < minRecruitTeamCount) {
      issues[ConcertEditField.recruitTeamCount] =
          ConcertEditIssue.belowJoinedTeams;
    }
    return issues;
  }

  /// 보낼 전체 교체 값. [validate]가 빈 결과일 때만 부른다.
  ConcertUpdate toUpdate() {
    final original = ConcertUpdate.fromDetail(source);
    return original.copyWith(
      title: _titleChanged ? title.trim() : original.title,
      genres: _genresChanged ? genres.toList() : original.genres,
      genreCustomName: customGenreSelected ? genreCustomName.trim() : null,
      recruitTeamCount: recruitTeamCount,
      performDate: performDate,
      startTime: _timeChanged
          ? (timeUndecided ? null : _time(startTime, original.startTime))
          : original.startTime,
      endTime: _timeChanged
          ? (timeUndecided ? null : _time(endTime, original.endTime))
          : original.endTime,
      place: _placeChanged
          ? (placeUndecided || place.trim().isEmpty ? null : place.trim())
          : original.place,
      address: _addressChanged
          ? (placeUndecided || address.trim().isEmpty ? null : address.trim())
          : original.address,
      coordinates: _coordinates,
      region: _region,
      rentalFee: _rentalFeeChanged
          ? (rentalFeeUndecided ? null : int.parse(rentalFee))
          : original.rentalFee,
    );
  }

  /// 저장하면 실제로 바뀌는 항목. 확인 팝업에 줄로 보이고, 비어 있으면 보낼 것이 없다.
  /// [validate]가 빈 결과일 때만 부른다.
  List<ConcertEditField> changedFields() {
    final before = ConcertUpdate.fromDetail(source);
    final after = toUpdate();
    return [
      if (after.title != before.title) ConcertEditField.title,
      if (!sameGenres(after.genres, before.genres) ||
          after.selectedGenreCustomName != before.selectedGenreCustomName)
        ConcertEditField.genres,
      if (after.performDate != before.performDate) ConcertEditField.performDate,
      if (!sameConcertTime(after.startTime, before.startTime) ||
          !sameConcertTime(after.endTime, before.endTime))
        ConcertEditField.time,
      if (after.place != before.place ||
          (after.address == before.address &&
              (!sameVenueCoordinates(after.coordinates, before.coordinates) ||
                  after.region != before.region)))
        ConcertEditField.place,
      if (after.address != before.address) ConcertEditField.address,
      if (after.rentalFee != before.rentalFee) ConcertEditField.rentalFee,
      if (after.recruitTeamCount != before.recruitTeamCount)
        ConcertEditField.recruitTeamCount,
    ];
  }

  /// 원래 시각과 같은 `HH:mm`이면 원래 문자열(초 포함)을 그대로 보낸다.
  static String _time(String input, String? original) =>
      original != null && _hourMinute(original) == input
      ? original
      : '$input:00';

  static String _hourMinute(String? time) =>
      time == null || time.length < 5 ? (time ?? '') : time.substring(0, 5);

  static bool _isHourMinute(String time) =>
      RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(time);
}
