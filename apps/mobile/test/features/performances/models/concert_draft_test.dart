import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/models/concert_draft.dart';
import 'package:highfive/features/performances/models/concert_genre.dart';
import 'package:highfive/features/performances/models/concert_venue.dart';

/// 기기 시각이 오후여도 날짜만 본다.
final _today = DateTime(2026, 11, 28, 15, 30);

ConcertDraft _draft({
  String title = '겨울 합동공연',
  Set<ConcertGenre> genres = const {ConcertGenre.rock},
  String? genreCustomName,
  int recruitTeamCount = 1,
  DateTime? performDate,
  bool withoutDate = false,
  ConcertVenue? venue,
  bool timeUndecided = true,
  String startTime = '',
  String endTime = '',
  bool rentalFeeUndecided = true,
  String rentalFee = '',
}) => ConcertDraft(
  title: title,
  venue: venue,
  genres: genres,
  genreCustomName: genreCustomName,
  recruitTeamCount: recruitTeamCount,
  performDate: withoutDate ? null : performDate ?? DateTime(2026, 12, 20),
  timeUndecided: timeUndecided,
  startTimeText: startTime,
  endTimeText: endTime,
  rentalFeeUndecided: rentalFeeUndecided,
  rentalFeeText: rentalFee,
);

Map<ConcertDraftField, ConcertDraftError> _errors(ConcertDraft draft) =>
    draft.validate(today: _today);

void main() {
  test('필수값을 채우고 대관비가 미정이면 고칠 항목이 없고 대관비는 보내지 않는다', () {
    final draft = _draft();

    expect(_errors(draft), isEmpty);
    expect(draft.rentalFee, isNull);
  });

  test('제목은 앞뒤 공백을 빼고 1~30자여야 한다', () {
    expect(_errors(_draft(title: '   ')), {
      ConcertDraftField.title: ConcertDraftError.missing,
    });
    expect(_errors(_draft(title: '가' * ConcertDraft.titleMaxLength)), isEmpty);
    expect(_errors(_draft(title: ' ${'가' * 30} ')), isEmpty);
    expect(_errors(_draft(title: '가' * 31)), {
      ConcertDraftField.title: ConcertDraftError.tooLong,
    });
  });

  test('장르를 하나도 고르지 않으면 장르를 고치라고 한다', () {
    expect(_errors(_draft(genres: const {})), {
      ConcertDraftField.genres: ConcertDraftError.missing,
    });
  });

  test('직접입력 장르는 앞뒤 공백을 빼고 완성형 한글·영문·숫자 1~10자를 허용한다', () {
    ConcertDraft custom(String? name) =>
        _draft(genres: const {ConcertGenre.etc}, genreCustomName: name);

    for (final name in [null, '', '   ', '포크 록', 'R&B', 'ㄱ', '🎸', '가' * 11]) {
      expect(_errors(custom(name)), {
        ConcertDraftField.genres: ConcertDraftError.invalidCustomGenre,
      }, reason: name);
    }
    for (final name in [' 가 ', '소울RnB2', 'A' * 10]) {
      final draft = custom(name);
      expect(_errors(draft), isEmpty);
      expect(draft.genreCustomName, name.trim());
    }
  });

  test('공연 날짜는 꼭 고르고 오늘보다 이전이면 안 된다 (오늘은 된다)', () {
    expect(_errors(_draft(withoutDate: true)), {
      ConcertDraftField.performDate: ConcertDraftError.missing,
    });
    expect(_errors(_draft(performDate: DateTime(2026, 11, 27, 23, 59))), {
      ConcertDraftField.performDate: ConcertDraftError.pastDate,
    });
    expect(_errors(_draft(performDate: DateTime(2026, 11, 28))), isEmpty);
  });

  test('장소가 미정이면 허용하고 선택한 결과의 장소명과 주소 길이를 검증한다', () {
    Map<ConcertDraftField, ConcertDraftError> validate(
      String name,
      String address,
    ) => _errors(
      _draft(
        venue: ConcertVenue(name: name, address: address),
      ),
    );
    expect(_errors(_draft()), isEmpty);
    expect(validate('가' * 100, '나' * 200), isEmpty);
    expect(validate('가', ''), isEmpty);
    expect(validate(' ', ''), {
      ConcertDraftField.venue: ConcertDraftError.missing,
    });
    for (final (name, address) in [('가' * 101, ''), ('가', '나' * 201)]) {
      expect(validate(name, address), {
        ConcertDraftField.venue: ConcertDraftError.tooLong,
      });
    }
  });

  test('대관비가 미정이 아니면 0 이상 2,147,483,647 이하 숫자여야 한다', () {
    Map<ConcertDraftField, ConcertDraftError> fee(String text) =>
        _errors(_draft(rentalFeeUndecided: false, rentalFee: text));
    const invalid = {
      ConcertDraftField.rentalFee: ConcertDraftError.invalidAmount,
    };

    expect(fee(''), {ConcertDraftField.rentalFee: ConcertDraftError.missing});
    expect(fee('0'), isEmpty);
    expect(fee('${ConcertDraft.rentalFeeMax}'), isEmpty);
    expect(fee('2147483648'), invalid);
    expect(fee('99999999999999999999'), invalid);
    expect(fee('-1'), invalid);
    expect(fee('1,000'), invalid);
    expect(
      _draft(rentalFeeUndecided: false, rentalFee: ' 500000 ').rentalFee,
      500000,
    );
  });

  test('모집 팀 수는 주최 팀을 빼고 1팀 이상이어야 한다', () {
    for (final count in [-1, 0]) {
      expect(_errors(_draft(recruitTeamCount: count)), {
        ConcertDraftField.recruitTeamCount: ConcertDraftError.belowMinimum,
      });
    }
    expect(_errors(_draft(recruitTeamCount: 1)), isEmpty);
  });

  test('대관비가 미정이면 적어 둔 값은 보지 않는다', () {
    final draft = _draft(rentalFeeUndecided: true, rentalFee: 'abc');

    expect(_errors(draft), isEmpty);
    expect(draft.rentalFee, isNull);
  });

  test('시간은 미정이거나 시작과 종료를 함께 골라야 한다', () {
    for (final (start, end, error) in [
      ('', '', ConcertDraftError.missing),
      ('18:00', '', ConcertDraftError.timePair),
      ('', '21:00', ConcertDraftError.timePair),
    ]) {
      expect(
        _errors(_draft(timeUndecided: false, startTime: start, endTime: end)),
        {ConcertDraftField.time: error},
      );
    }
    final chosen = _draft(
      timeUndecided: false,
      startTime: '18:00',
      endTime: '21:30',
    );
    expect(_errors(chosen), isEmpty);
    expect((chosen.startTime, chosen.endTime), ('18:00:00', '21:30:00'));

    // 골랐다가 미정으로 되돌리면 적어 둔 시간을 보내지 않는다.
    final undecided = _draft(startTime: '18:00');
    expect(_errors(undecided), isEmpty);
    expect((undecided.startTime, undecided.endTime), (null, null));
  });

  test('여러 항목이 틀리면 모두 한 번에 알려 준다', () {
    expect(
      _errors(
        _draft(
          title: '',
          genres: const {},
          recruitTeamCount: 0,
          withoutDate: true,
          timeUndecided: false,
          venue: const ConcertVenue(name: '', address: ''),
          rentalFeeUndecided: false,
        ),
      ).keys,
      unorderedEquals(ConcertDraftField.values),
    );
  });
}
