import { useCallback, useEffect, useRef, useState } from 'react';
import { HttpError } from '../../../shared/api/http';
import { fetchMyTicket, type MyTicket, type MyTicketRequest } from '../api/ticketsApi';

/** 화면이 안내를 고르는 조회 실패 종류 */
export type MyTicketFailure =
  /** BOOKING_006: 이 번호로 신청한 기록이 없음 */
  | 'noRecord'
  /** BOOKING_007: 번호 또는 비밀번호 불일치 */
  | 'mismatch'
  /** BOOKING_022: 5번 틀려 30분 잠김 */
  | 'locked'
  /** TICKET_001: 페이지 없음 */
  | 'notFound'
  /** COMMON_004 등 입력 오류 */
  | 'invalid'
  /** 응답을 받지 못함 */
  | 'network';

export type MyTicketOutcome =
  { ok: true; ticket: MyTicket } | { ok: false; failure: MyTicketFailure };

const failureByCode: Record<string, MyTicketFailure> = {
  BOOKING_006: 'noRecord',
  BOOKING_007: 'mismatch',
  BOOKING_022: 'locked',
  TICKET_001: 'notFound',
};

/**
 * 내 티켓 조회 명령. 요청 중에는 다시 보내지 않고(`null`), 화면을 떠난 뒤 도착한 응답도 `null`로 버린다.
 * 번호·비밀번호는 요청 본문으로만 보내고 저장하지 않는다.
 */
export function useMyTicketLookup(slug: string) {
  const [pending, setPending] = useState(false);
  const inFlight = useRef(false);
  const mounted = useRef(true);

  useEffect(() => {
    mounted.current = true;
    return () => {
      mounted.current = false;
    };
  }, []);

  const lookup = useCallback(
    async (request: MyTicketRequest): Promise<MyTicketOutcome | null> => {
      if (inFlight.current) return null;
      inFlight.current = true;
      setPending(true);
      let outcome: MyTicketOutcome;
      try {
        outcome = { ok: true, ticket: await fetchMyTicket(slug, request) };
      } catch (error) {
        const failure =
          error instanceof HttpError ? (failureByCode[error.code ?? ''] ?? 'invalid') : 'network';
        outcome = { ok: false, failure };
      }
      inFlight.current = false;
      if (!mounted.current) return null;
      setPending(false);
      return outcome;
    },
    [slug],
  );

  return { lookup, pending };
}
