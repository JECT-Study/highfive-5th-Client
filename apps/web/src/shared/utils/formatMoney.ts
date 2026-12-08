/** `30000` → `30,000원` */
export function formatMoney(amount: number): string {
  return `${amount.toLocaleString('ko-KR')}원`;
}
