/** 한국 번호를 자동 완성하거나 국제 형식으로 붙여넣어도 국내 표기로 입력한다. */
function domesticDigits(value: string): string {
  return value
    .trimStart()
    .replace(/^\+82[\s.-]*(?:\(0\)|0)?/, '0')
    .replace(/\D/g, '');
}

/** 관객이 입력하는 휴대폰 번호는 최대 11자리 */
export function phoneDigits(value: string): string {
  return domesticDigits(value).slice(0, 11);
}

/** 입력 중에도 쓴다. `01012345678` → `010-1234-5678`, `0101234` → `010-1234` */
export function formatPhone(value: string): string {
  const digits = phoneDigits(value);
  if (digits.length < 4) return digits;
  if (digits.length < 8) return `${digits.slice(0, 3)}-${digits.slice(3)}`;
  // 010은 입력 중 10자리일 때도 가운데 네 자리를 그대로 둔다.
  const middle = digits.length === 10 && !digits.startsWith('010') ? 6 : 7;
  return `${digits.slice(0, 3)}-${digits.slice(3, middle)}-${digits.slice(middle)}`;
}

/** 공연 문의처에는 유선·대표·안심번호도 온다. 긴 번호를 휴대폰 길이로 자르지 않는다. */
export function formatContactPhone(value: string): string {
  const digits = domesticDigits(value);
  if (digits.length > 11 || digits.length < 8) return value;
  if (digits.length === 8 && digits.startsWith('1')) {
    return `${digits.slice(0, 4)}-${digits.slice(4)}`;
  }
  if (digits.startsWith('02') && (digits.length === 9 || digits.length === 10)) {
    return `02-${digits.slice(2, -4)}-${digits.slice(-4)}`;
  }
  if (digits.length < 10) return value;
  return formatPhone(digits);
}

/** 010은 11자리, 011·016·017·018·019는 10~11자리 */
export function isMobilePhone(value: string): boolean {
  return /^(010\d{8}|01[16789]\d{7,8})$/.test(domesticDigits(value));
}
