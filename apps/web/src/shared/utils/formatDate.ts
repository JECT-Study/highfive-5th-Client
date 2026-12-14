// 서버의 날짜·시각 문자열(시간대 없음)을 그대로 읽는다. Date로 바꾸면 기기 시간대에 따라 날짜가 밀릴 수 있다.

const weekdays = ['일', '월', '화', '수', '목', '금', '토'];

function dateParts(value: string) {
  const [year, month, day] = value.slice(0, 10).split('-').map(Number);
  const weekday = weekdays[new Date(Date.UTC(year, month - 1, day)).getUTCDay()];
  const pad = (n: number) => String(n).padStart(2, '0');
  return { year, month: pad(month), day: pad(day), weekday };
}

/** `19:00:00`, `2026-10-10T19:00:00` 모두 받는다 */
function timeParts(value: string) {
  const time = value.includes('T') ? value.split('T')[1] : value;
  const [hour, minute] = time.split(':').map(Number);
  return { hour, minute: String(minute).padStart(2, '0') };
}

/** `2026-10-12` → `2026.10.12 (월)` */
export function formatDate(value: string): string {
  const { year, month, day, weekday } = dateParts(value);
  return `${year}.${month}.${day} (${weekday})`;
}

/** `2026-10-12` → `10.12 (월)` */
export function formatShortDate(value: string): string {
  const { month, day, weekday } = dateParts(value);
  return `${month}.${day} (${weekday})`;
}

/** `19:00:00` → `19:00` */
export function formatTime(value: string): string {
  const { hour, minute } = timeParts(value);
  return `${String(hour).padStart(2, '0')}:${minute}`;
}

/** `19:00:00` → `오후 7:00` */
export function formatMeridiemTime(value: string): string {
  const { hour, minute } = timeParts(value);
  const meridiem = hour < 12 ? '오전' : '오후';
  const hour12 = hour % 12 === 0 ? 12 : hour % 12;
  return `${meridiem} ${hour12}:${minute}`;
}

/** `2026-10-10T23:59:00` → `2026.10.10 (토) 23:59` */
export function formatDateTime(value: string): string {
  return `${formatDate(value)} ${formatTime(value)}`;
}

/** `2026-10-12T18:42:00` → `10.12 18:42` (요일 없이) */
export function formatMonthDayTime(value: string): string {
  const { month, day } = dateParts(value);
  return `${month}.${day} ${formatTime(value)}`;
}
