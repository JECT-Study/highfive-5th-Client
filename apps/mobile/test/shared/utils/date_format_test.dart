import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/utils/date_format.dart';

void main() {
  group('formatLocalDate', () {
    test('서버 날짜를 점과 요일이 있는 화면 날짜로 바꾼다', () {
      expect(formatLocalDate('2026-12-20'), '2026.12.20 (일)');
      expect(formatLocalDate('2026-10-12'), '2026.10.12 (월)');
    });

    test('없거나 형식이 다르거나 없는 날짜면 null이다', () {
      for (final value in [
        null,
        '',
        '2026/12/20',
        '2026-12-20T19:00:00',
        '2026-02-30',
        '2026-13-01',
      ]) {
        expect(formatLocalDate(value), isNull, reason: '$value');
      }
    });
  });

  test('formatLocalMonthDayKorean은 날짜를 홈 카드 표기로 바꾸고 잘못된 값은 받지 않는다', () {
    expect(formatLocalMonthDayKorean('2026-10-12'), '10월 12일 (월)');
    expect(formatLocalMonthDayKorean('2027-01-05'), '1월 5일 (화)');
    expect(formatLocalMonthDayKorean('2026-02-30'), isNull);
    expect(formatLocalMonthDayKorean(null), isNull);
  });

  group('formatLocalMonthDay', () {
    test('서버 날짜를 월.일(요일) 카드 날짜로 바꾼다', () {
      expect(formatLocalMonthDay('2026-12-20'), '12.20(일)');
      expect(formatLocalMonthDay('2027-01-05'), '01.05(화)');
    });

    test('없거나 형식이 다르거나 없는 날짜면 null이다', () {
      for (final value in [null, '', '2026/12/20', '2026-02-30']) {
        expect(formatLocalMonthDay(value), isNull, reason: '$value');
      }
    });
  });

  group('formatLocalDateDotted', () {
    test('서버 날짜를 연.월.일 이력 날짜로 바꾼다', () {
      expect(formatLocalDateDotted('2026-10-02'), '2026.10.02');
    });

    test('없거나 형식이 다르거나 없는 날짜면 null이다', () {
      for (final value in [null, '', '2026/10/02', '2026-13-01']) {
        expect(formatLocalDateDotted(value), isNull, reason: '$value');
      }
    });
  });

  group('formatLocalTime', () {
    test('초가 있든 없든 시와 분만 남긴다', () {
      expect(formatLocalTime('19:00:00'), '19:00');
      expect(formatLocalTime('09:05'), '09:05');
      expect(formatLocalTime('21:30:15.123'), '21:30');
      expect(formatLocalTime('23:59:59'), '23:59');
    });

    test('없거나 형식이 다르거나 범위를 넘으면 null이다', () {
      for (final value in [
        null,
        '',
        '7:00',
        '24:00',
        '12:60',
        '19:00:',
        '19:00:60',
        '19:00:99',
      ]) {
        expect(formatLocalTime(value), isNull, reason: '$value');
      }
    });
  });

  group('daysUntilLocalDate', () {
    test('오늘의 시각과 상관없이 남은 날 수를 센다', () {
      expect(
        daysUntilLocalDate('2026-12-20', DateTime(2026, 11, 28, 23, 59)),
        22,
      );
      expect(daysUntilLocalDate('2026-11-28', DateTime(2026, 11, 28, 0, 1)), 0);
      expect(daysUntilLocalDate('2026-11-27', DateTime(2026, 11, 28)), -1);
    });

    test('해·달이 바뀌고 윤년이어도 하루씩 센다', () {
      expect(daysUntilLocalDate('2027-01-01', DateTime(2026, 12, 31)), 1);
      expect(daysUntilLocalDate('2028-03-01', DateTime(2028, 2, 28)), 2);
    });

    test('날짜가 없거나 형식이 다르면 null이다', () {
      expect(daysUntilLocalDate(null, DateTime(2026, 11, 28)), isNull);
      expect(daysUntilLocalDate('12/20', DateTime(2026, 11, 28)), isNull);
    });
  });

  group('formatRelativeTime', () {
    final now = DateTime(2026, 12, 3, 12);

    test('지난 시간을 분·시간·일로 센다', () {
      expect(formatRelativeTime(now, now), '방금 전');
      expect(
        formatRelativeTime(now.add(const Duration(minutes: 3)), now),
        '방금 전',
      );
      expect(formatRelativeTime(DateTime(2026, 12, 3, 11, 50), now), '10분 전');
      expect(formatRelativeTime(DateTime(2026, 12, 3, 7), now), '5시간 전');
      expect(formatRelativeTime(DateTime(2026, 11, 30, 12), now), '3일 전');
    });

    test('오래된 글도 며칠 전으로 보인다', () {
      expect(formatRelativeTime(DateTime(2026, 11, 26, 12), now), '7일 전');
      expect(formatRelativeTime(DateTime(2026, 9, 4, 12), now), '90일 전');
    });
  });
}
