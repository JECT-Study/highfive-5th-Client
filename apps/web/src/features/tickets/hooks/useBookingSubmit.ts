import { useCallback, useEffect, useRef, useState } from 'react';
import { HttpError } from '../../../shared/api/http';
import { createBooking, type BookingRequest, type BookingResult } from '../api/ticketsApi';

/** 화면이 안내를 고르는 신청 실패 종류 */
export type BookingFailure =
  /** BOOKING_002: 남은 수량 초과 */
  | 'soldOut'
  /** BOOKING_001: 일시중지·마감 */
  | 'unavailable'
  /** BOOKING_003: 같은 번호로 이미 신청 */
  | 'duplicate'
  /** BOOKING_005: 출연 밴드가 아님 */
  | 'invalidBand'
  /** TICKET_001: 페이지 없음 */
  | 'notFound'
  /** COMMON_004·BOOKING_004 등 입력 오류 */
  | 'invalid'
  /** 응답을 받지 못함 */
  | 'network';

export type BookingOutcome =
  { ok: true; result: BookingResult } | { ok: false; failure: BookingFailure };

const failureByCode: Record<string, BookingFailure> = {
  BOOKING_001: 'unavailable',
  BOOKING_002: 'soldOut',
  BOOKING_003: 'duplicate',
  BOOKING_005: 'invalidBand',
  TICKET_001: 'notFound',
};

/**
 * 티켓 신청 명령. 요청 중에는 다시 보내지 않고(`null`), 화면을 떠난 뒤 도착한 응답도 `null`로 버린다.
 * 같은 번호로 다시 보내도 서버가 BOOKING_003으로 막으므로, 응답을 못 받았을 때 다시 시도해도 중복 신청이 되지 않는다.
 */
export function useBookingSubmit(slug: string) {
  const [pending, setPending] = useState(false);
  const inFlight = useRef(false);
  const mounted = useRef(true);

  useEffect(() => {
    mounted.current = true;
    return () => {
      mounted.current = false;
    };
  }, []);

  const submit = useCallback(
    async (request: BookingRequest): Promise<BookingOutcome | null> => {
      if (inFlight.current) return null;
      inFlight.current = true;
      setPending(true);
      let outcome: BookingOutcome;
      try {
        outcome = { ok: true, result: await createBooking(slug, request) };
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

  return { submit, pending };
}
