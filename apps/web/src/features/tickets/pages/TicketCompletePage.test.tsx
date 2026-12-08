import { act, cleanup, fireEvent, render, screen } from '@testing-library/react';
import { createMemoryRouter, RouterProvider } from 'react-router';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { routes } from '../../../app/routes';
import type { BookingResult } from '../api/ticketsApi';
import { bookingResultFixture } from '../api/ticketsFixtures';
import type { ApplyCompletion } from '../applyCompletion';
import { TicketCompletePage } from './TicketCompletePage';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

function renderComplete(result?: BookingResult) {
  const state: ApplyCompletion | undefined = result && {
    result,
    performDate: '2026-10-12',
    startTime: '19:00:00',
  };
  const router = createMemoryRouter(
    [
      { path: routes.ticketPage, element: <p>concert</p> },
      { path: routes.ticketComplete, element: <TicketCompletePage /> },
      { path: routes.myTicket, element: <p>my ticket</p> },
    ],
    { initialEntries: [{ pathname: '/t/8Kq2Zp/complete', state }] },
  );
  render(<RouterProvider router={router} />);
  return router;
}

describe('TicketCompletePage', () => {
  it('온라인 결제는 입금 계좌와 금액을 보여주고 복사할 수 있다', async () => {
    const writeText = vi.fn().mockResolvedValue(undefined);
    vi.stubGlobal('navigator', { clipboard: { writeText } });
    const router = renderComplete(bookingResultFixture());

    expect(screen.getByText('국민은행 123456-78-901234')).toBeDefined();
    expect(screen.getByText('조하은')).toBeDefined();
    expect(screen.getByText('김민수 | 010-1234-5678')).toBeDefined();
    expect(screen.getByText('10.12 (월) 오후 7:00')).toBeDefined();

    const [amountCopy] = screen.getAllByRole('button', { name: '복사' });
    await act(async () => fireEvent.click(amountCopy));
    expect(writeText).toHaveBeenCalledWith('30000');
    expect(screen.getByRole('status')).toBeDefined();
    router.dispose();
  });

  it('현장 결제는 계좌를 보여주지 않는다', () => {
    const router = renderComplete(
      bookingResultFixture({ status: 'ONSITE', payType: 'ONSITE', account: null }),
    );

    expect(screen.queryByText(/123456-78-901234/)).toBeNull();
    expect(screen.queryByRole('button', { name: '복사' })).toBeNull();
    expect(screen.getByText('30,000원')).toBeDefined();
    router.dispose();
  });

  it('링크 복사하기는 공연 페이지 주소를 복사한다', async () => {
    const writeText = vi.fn().mockResolvedValue(undefined);
    vi.stubGlobal('navigator', { clipboard: { writeText } });
    const router = renderComplete(bookingResultFixture());

    await act(async () => fireEvent.click(screen.getByRole('button', { name: '링크 복사하기' })));
    expect(writeText).toHaveBeenCalledWith(`${window.location.origin}/t/8Kq2Zp`);
    router.dispose();
  });

  it('내 티켓 조회하기로 내 티켓 조회에 들어간다', () => {
    const router = renderComplete(bookingResultFixture());

    fireEvent.click(screen.getByRole('button', { name: '내 티켓 조회하기' }));
    expect(router.state.location.pathname).toBe('/t/8Kq2Zp/my');
    router.dispose();
  });

  it('신청 결과 없이 들어오면 공연 페이지로 보낸다', async () => {
    const router = renderComplete();

    expect(await screen.findByText('concert')).toBeDefined();
    router.dispose();
  });
});
