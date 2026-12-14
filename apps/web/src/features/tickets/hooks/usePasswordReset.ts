import { useCallback, useEffect, useRef, useState } from 'react';
import { HttpError } from '../../../shared/api/http';
import { requestResetCode, resetPassword, verifyResetCode } from '../api/ticketsApi';

/** 화면이 안내를 고르는 비밀번호 찾기 실패 종류 */
export type ResetFailure =
  /** BOOKING_014: 이 번호로 신청한 내역 없음 */
  | 'noRecord'
  /** BOOKING_017: 인증번호를 3번 틀려 5분 잠김 */
  | 'locked'
  /** BOOKING_020: 1분 안에 다시 받기 */
  | 'tooSoon'
  /** BOOKING_021: 하루 5번 넘게 받기 */
  | 'dailyLimit'
  /** BOOKING_019: 문자 발송 실패 */
  | 'smsFailed'
  /** BOOKING_015: 인증번호 만료 */
  | 'expired'
  /** BOOKING_016: 인증번호 불일치 */
  | 'wrongCode'
  /** BOOKING_018: 인증 후 10분이 지났거나 이미 썼음 */
  | 'tokenExpired'
  /** TICKET_001: 페이지 없음 */
  | 'notFound'
  /** COMMON_004·BOOKING_004 등 입력 오류 */
  | 'invalid'
  /** 응답을 받지 못함 */
  | 'network';

export type ResetOutcome<T> = { ok: true; value: T } | { ok: false; failure: ResetFailure };

const failureByCode: Record<string, ResetFailure> = {
  BOOKING_014: 'noRecord',
  BOOKING_015: 'expired',
  BOOKING_016: 'wrongCode',
  BOOKING_017: 'locked',
  BOOKING_018: 'tokenExpired',
  BOOKING_019: 'smsFailed',
  BOOKING_020: 'tooSoon',
  BOOKING_021: 'dailyLimit',
  TICKET_001: 'notFound',
};

/**
 * 비밀번호 찾기 명령 (spec 39): 인증번호 받기 → 확인 → 새 비밀번호. 하나라도 요청 중이면 다시 보내지 않고(`null`),
 * 화면을 떠난 뒤 도착한 응답도 `null`로 버린다. 인증 결과 `resetToken`은 화면 메모리에만 둔다.
 */
export function usePasswordReset(slug: string) {
  const [pending, setPending] = useState(false);
  const inFlight = useRef(false);
  const mounted = useRef(true);

  useEffect(() => {
    mounted.current = true;
    return () => {
      mounted.current = false;
    };
  }, []);

  const run = useCallback(async <T>(call: () => Promise<T>): Promise<ResetOutcome<T> | null> => {
    if (inFlight.current) return null;
    inFlight.current = true;
    setPending(true);
    let outcome: ResetOutcome<T>;
    try {
      outcome = { ok: true, value: await call() };
    } catch (error) {
      const failure =
        error instanceof HttpError ? (failureByCode[error.code ?? ''] ?? 'invalid') : 'network';
      outcome = { ok: false, failure };
    }
    inFlight.current = false;
    if (!mounted.current) return null;
    setPending(false);
    return outcome;
  }, []);

  const sendCode = useCallback(
    (phone: string) => run(() => requestResetCode(slug, phone)),
    [run, slug],
  );
  const verify = useCallback(
    (phone: string, code: string) => run(() => verifyResetCode(slug, phone, code)),
    [run, slug],
  );
  const changePassword = useCallback(
    (resetToken: string, password: string) =>
      run(() => resetPassword(slug, { resetToken, password, passwordConfirm: password })),
    [run, slug],
  );

  return { sendCode, verify, changePassword, pending };
}
