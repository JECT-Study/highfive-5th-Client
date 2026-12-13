import { formatShortDate, formatTime } from '../../shared/utils/formatDate';
import { formatMoney } from '../../shared/utils/formatMoney';
import type { TicketPage } from './api/ticketsApi';
import { isFree } from './applyForm';

/** 1장 가격. 무료 공연은 `무료` */
export function priceLabel(page: TicketPage): string {
  return isFree(page) || page.price === null ? '무료' : formatMoney(page.price);
}

/** 수량에 맞춘 합계. 무료 공연은 `무료` */
export function totalLabel(page: TicketPage, quantity: number): string {
  return isFree(page) || page.price === null ? '무료' : formatMoney(page.price * quantity);
}

/** 신청 화면 공연 카드: `10.12 (월) 19:00 | 홍대 놀이터` */
export function summaryLine(page: TicketPage): string {
  const { performDate, startTime, place } = page.concert;
  return `${formatShortDate(performDate)} ${formatTime(startTime)} | ${place}`;
}

/** 지금 신청할 수 있는지. 판매 중이어도 남은 수량이 없으면 신청할 수 없다 */
export function canApply(page: TicketPage): boolean {
  return page.status === 'SELLING' && page.remainingCount > 0;
}
