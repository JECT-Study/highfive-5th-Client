/** 숫자만 남긴다. 휴대폰 번호는 최대 11자리 */
export function phoneDigits(value: string): string {
  return value.replace(/\D/g, '').slice(0, 11);
}

/** 입력 중에도 쓴다. `01012345678` → `010-1234-5678`, `0101234` → `010-1234` */
export function formatPhone(value: string): string {
  const digits = phoneDigits(value);
  if (digits.length < 4) return digits;
  if (digits.length < 8) return `${digits.slice(0, 3)}-${digits.slice(3)}`;
  // 10자리(011-123-4567)는 가운데 3자리
  const middle = digits.length === 10 ? 6 : 7;
  return `${digits.slice(0, 3)}-${digits.slice(3, middle)}-${digits.slice(middle)}`;
}

/** 010은 11자리, 011·016·017·018·019는 10~11자리 */
export function isMobilePhone(value: string): boolean {
  return /^(010\d{8}|01[16789]\d{7,8})$/.test(value.replace(/\D/g, ''));
}
