import { useCallback, useEffect, useRef, useState } from 'react';
import { HttpError } from '../../../shared/api/http';
import {
  cancelMyTicket,
  fetchMyTicket,
  type MyTicket,
  type MyTicketRequest,
} from '../api/ticketsApi';

/** 화면이 안내를 고르는 조회·취소 실패 종류 */
export type MyTicketFailure =
  /** BOOKING_006: 이 번호로 신청한 기록이 없음 */
  | 'noRecord'
  /** BOOKING_007: 번호 또는 비밀번호 불일치 */
  | 'mismatch'
  /** BOOKING_022: 5번 틀려 30분 잠김 */
  | 'locked'
  /** TICKET_001: 페이지 없음 */
  | 'notFound'
  /** BOOKING_008: 이미 입장했거나 취소함 (다른 기기에서 먼저 바뀜) */
  | 'notCancelable'
  /** BOOKING_009: 취소 마감 지남 */
  | 'deadlinePassed'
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
  BOOKING_008: 'notCancelable',
  BOOKING_009: 'deadlinePassed',
};

/**
 * 내 티켓 조회·취소 명령. 둘 중 하나라도 요청 중이면 다시 보내지 않고(`null`),
 * 화면을 떠난 뒤 도착한 응답도 `null`로 버린다. 번호·비밀번호는 요청 본문으로만 보내고 저장하지 않는다.
 * 취소가 됐는지 알 수 없으면(네트워크) 같은 취소를 다시 보내지 않고 화면이 조회로 실제 상태를 확인한다.
 */
export function useMyTicket(slug: string) {
  const [pending, setPending] = useState(false);
  const inFlight = useRef(false);
  const mounted = useRef(true);

  useEffect(() => {
    mounted.current = true;
    return () => {
      mounted.current = false;
    };
  }, []);

  const send = useCallback(
    async (
      call: typeof fetchMyTicket,
      request: MyTicketRequest,
    ): Promise<MyTicketOutcome | null> => {
      if (inFlight.current) return null;
      inFlight.current = true;
      setPending(true);
      let outcome: MyTicketOutcome;
      try {
        outcome = { ok: true, ticket: await call(slug, request) };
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

  const lookup = useCallback((request: MyTicketRequest) => send(fetchMyTicket, request), [send]);
  const cancel = useCallback((request: MyTicketRequest) => send(cancelMyTicket, request), [send]);

  return { lookup, cancel, pending };
}
