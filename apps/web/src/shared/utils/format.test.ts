import { describe, expect, it } from 'vitest';
import {
  formatDate,
  formatDateTime,
  formatMeridiemTime,
  formatMonthDayTime,
  formatShortDate,
  formatTime,
} from './formatDate';
import { formatMoney } from './formatMoney';
import { formatContactPhone, formatPhone, isMobilePhone, phoneDigits } from './phone';

describe('formatDate', () => {
  it('서버 날짜를 요일과 함께 보여준다', () => {
    expect(formatDate('2026-10-12')).toBe('2026.10.12 (월)');
    expect(formatShortDate('2026-10-12')).toBe('10.12 (월)');
  });

  it('시간대 없는 날짜·시각을 기기 시간대와 무관하게 읽는다', () => {
    expect(formatDateTime('2026-10-10T23:59:00')).toBe('2026.10.10 (토) 23:59');
    expect(formatMonthDayTime('2026-10-12T18:42:00')).toBe('10.12 18:42');
  });

  it('시각을 24시간·오전오후로 바꾼다', () => {
    expect(formatTime('19:00:00')).toBe('19:00');
    expect(formatTime('09:05')).toBe('09:05');
    expect(formatMeridiemTime('19:00:00')).toBe('오후 7:00');
    expect(formatMeridiemTime('00:30:00')).toBe('오전 12:30');
    expect(formatMeridiemTime('12:00:00')).toBe('오후 12:00');
  });
});

describe('formatMoney', () => {
  it('천 단위 쉼표와 원을 붙인다', () => {
    expect(formatMoney(30000)).toBe('30,000원');
    expect(formatMoney(0)).toBe('0원');
  });
});

describe('phone', () => {
  it('입력 중인 번호에 하이픈을 넣는다', () => {
    expect(formatPhone('010')).toBe('010');
    expect(formatPhone('0101234')).toBe('010-1234');
    expect(formatPhone('0101234567')).toBe('010-1234-567');
    expect(formatPhone('+82 10 1234 5678')).toBe('010-1234-5678');
    expect(formatPhone('+82 (0)10-1234-5678')).toBe('010-1234-5678');
    expect(formatPhone('01012345678')).toBe('010-1234-5678');
    expect(formatPhone('0111234567')).toBe('011-123-4567');
    expect(formatPhone('010-1234-56789')).toBe('010-1234-5678');
  });

  it('숫자만 남긴다', () => {
    expect(phoneDigits('010-1234-5678')).toBe('01012345678');
  });

  it('주최 측 유선·대표번호를 구분하고 긴 안심번호를 자르지 않는다', () => {
    expect(formatContactPhone('021234567')).toBe('02-123-4567');
    expect(formatContactPhone('0212345678')).toBe('02-1234-5678');
    expect(formatContactPhone('15881234')).toBe('1588-1234');
    expect(formatContactPhone('0507-1234-5678')).toBe('0507-1234-5678');
  });

  it('휴대폰 번호 형식만 통과시킨다', () => {
    expect(isMobilePhone('010-1234-5678')).toBe(true);
    expect(isMobilePhone('0111234567')).toBe(true);
    expect(isMobilePhone('02-123-4567')).toBe(false);
    expect(isMobilePhone('010-1234-567')).toBe(false);
    expect(isMobilePhone('010123456789')).toBe(false);
  });
});
