import { useCallback, useEffect, useState } from 'react';
import { HttpError } from '../../../shared/api/http';
import { fetchTicketPage, type TicketPage } from '../api/ticketsApi';

export type TicketPageState =
  | { status: 'loading' }
  | { status: 'ready'; page: TicketPage }
  /** TICKET_001: 없는 링크이거나 다시 만들기 전의 링크 */
  | { status: 'notFound' }
  | { status: 'error' };

/**
 * 신청 링크의 공연 페이지를 읽는다. slug가 바뀌거나 화면을 떠난 뒤 도착한 응답은 버린다.
 * `reload`는 오류 화면의 다시 시도에 쓴다.
 */
export function useTicketPage(slug: string) {
  const [state, setState] = useState<TicketPageState>({ status: 'loading' });
  const [attempt, setAttempt] = useState(0);

  useEffect(() => {
    let active = true;
    fetchTicketPage(slug).then(
      (page) => {
        if (active) setState({ status: 'ready', page });
      },
      (error: unknown) => {
        if (!active) return;
        const notFound = error instanceof HttpError && error.code === 'TICKET_001';
        setState({ status: notFound ? 'notFound' : 'error' });
      },
    );
    return () => {
      active = false;
    };
  }, [slug, attempt]);

  const reload = useCallback(() => {
    setState({ status: 'loading' });
    setAttempt((n) => n + 1);
  }, []);

  return { state, reload };
}
