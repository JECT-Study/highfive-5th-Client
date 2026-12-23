import '../../bands/models/band_rules.dart' show isValidCustomName;
import 'concert_genre.dart';
import 'concert_venue.dart';

/// 생성 폼에서 고칠 수 있는 항목. 순서는 화면 위에서 아래 순서다.
enum ConcertDraftField {
  title,
  genres,
  performDate,
  time,
  venue,
  rentalFee,
  recruitTeamCount,
}

/// 항목을 고쳐야 하는 이유. 안내 문구는 화면이 정한다.
enum ConcertDraftError {
  /// 비었다 (제목·장르·날짜, 미정이 아닌데 비운 시간·대관비).
  missing,

  /// 제목·장소명·주소가 서버의 길이 제한을 넘는다.
  tooLong,

  /// 직접입력 장르가 비었거나 형식에 맞지 않는다.
  invalidCustomGenre,

  /// 오늘보다 이전 날짜다.
  pastDate,

  /// 시작·종료 시간 중 하나만 골랐다 (서버 `CONCERT_010`).
  timePair,

  /// 모집할 팀 수가 [ConcertDraft.minRecruitTeamCount]보다 적다.
  belowMinimum,

  /// 대관비가 숫자가 아니거나 [ConcertDraft.rentalFeeMax]원을 넘는다.
  invalidAmount,
}

/// 합동공연 만들기 폼의 입력값. Swagger `ConcertCreateRequest` 검증과 같은 규칙으로 [validate]한다.
///
/// 장소는 선택 사항이며 미정인 경우 null이다.
class ConcertDraft {
  const ConcertDraft({
    required this.title,
    required this.genres,
    this._genreCustomName,
    required this.recruitTeamCount,
    required this.performDate,
    this.timeUndecided = true,
    this.startTimeText = '',
    this.endTimeText = '',
    this.venue,
    required this.rentalFeeUndecided,
    required this.rentalFeeText,
  });

  /// 서버 `title` 최대 길이.
  static const titleMaxLength = 30;

  /// 서버 `rentalFee`(Integer) 최댓값.
  static const rentalFeeMax = 2147483647;

  /// 모집할 팀 수 최솟값. 주최 팀은 빼고 센다 (서버 `recruitTeamCount` 1 이상).
  static const minRecruitTeamCount = 1;

  static final _digits = RegExp(r'^\d+$');

  final String title;
  final Set<ConcertGenre> genres;
  final String? _genreCustomName;

  /// ETC를 고른 경우에만 앞뒤 공백을 제거한 장르명을 보낸다.
  String? get genreCustomName =>
      genres.contains(ConcertGenre.etc) ? _genreCustomName?.trim() : null;

  final int recruitTeamCount;
  final DateTime? performDate;

  /// 공연 시간 "아직 미정이에요".
  final bool timeUndecided;

  /// `HH:mm`. 고르기 전이면 비어 있다.
  final String startTimeText;
  final String endTimeText;

  /// 보낼 시간(`HH:mm:ss`). 미정이면 null. [validate]를 통과한 값에서만 읽는다.
  String? get startTime => timeUndecided ? null : '$startTimeText:00';
  String? get endTime => timeUndecided ? null : '$endTimeText:00';

  final ConcertVenue? venue;

  /// 전체 대관비 "아직 미정이에요".
  final bool rentalFeeUndecided;
  final String rentalFeeText;

  /// 보낼 대관비. 미정이면 null. [validate]를 통과한 값에서만 읽는다.
  int? get rentalFee =>
      rentalFeeUndecided ? null : int.parse(rentalFeeText.trim());

  /// 고쳐야 할 항목. 비어 있으면 보낼 수 있다. [today]의 시각은 보지 않는다.
  Map<ConcertDraftField, ConcertDraftError> validate({
    required DateTime today,
  }) {
    final errors = <ConcertDraftField, ConcertDraftError>{};
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      errors[ConcertDraftField.title] = ConcertDraftError.missing;
    } else if (trimmedTitle.length > titleMaxLength) {
      errors[ConcertDraftField.title] = ConcertDraftError.tooLong;
    }
    if (validateGenres(genres, _genreCustomName) case final error?) {
      errors[ConcertDraftField.genres] = error;
    }
    final date = performDate;
    if (date == null) {
      errors[ConcertDraftField.performDate] = ConcertDraftError.missing;
    } else if (_dateOnly(date).isBefore(_dateOnly(today))) {
      errors[ConcertDraftField.performDate] = ConcertDraftError.pastDate;
    }
    if (!timeUndecided) {
      if (validateTime(startTimeText, endTimeText) case final error?) {
        errors[ConcertDraftField.time] = error;
      }
    }
    if (recruitTeamCount < minRecruitTeamCount) {
      errors[ConcertDraftField.recruitTeamCount] =
          ConcertDraftError.belowMinimum;
    }
    if (validateVenue(venue) case final error?) {
      errors[ConcertDraftField.venue] = error;
    }
    if (!rentalFeeUndecided) {
      final fee = rentalFeeText.trim();
      if (fee.isEmpty) {
        errors[ConcertDraftField.rentalFee] = ConcertDraftError.missing;
      } else if (!_digits.hasMatch(fee) ||
          (int.tryParse(fee) ?? rentalFeeMax + 1) > rentalFeeMax) {
        errors[ConcertDraftField.rentalFee] = ConcertDraftError.invalidAmount;
      }
    }
    return errors;
  }

  static ConcertDraftError? validateTime(String start, String end) {
    if (start.isEmpty && end.isEmpty) return ConcertDraftError.missing;
    if (start.isEmpty || end.isEmpty) return ConcertDraftError.timePair;
    return null;
  }

  static ConcertDraftError? validateVenue(ConcertVenue? venue) {
    if (venue == null) return null;
    if (venue.name.trim().isEmpty) return ConcertDraftError.missing;
    if (venue.name.trim().length > ConcertVenue.nameMaxLength ||
        venue.address.trim().length > ConcertVenue.addressMaxLength) {
      return ConcertDraftError.tooLong;
    }
    return null;
  }

  static ConcertDraftError? validateGenres(
    Set<ConcertGenre> genres,
    String? customName,
  ) {
    if (genres.isEmpty) return ConcertDraftError.missing;
    if (genres.contains(ConcertGenre.etc) &&
        !isValidCustomName(customName ?? '')) {
      return ConcertDraftError.invalidCustomGenre;
    }
    return null;
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
