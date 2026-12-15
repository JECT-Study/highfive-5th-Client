import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { createMemoryRouter, RouterProvider } from 'react-router';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { routes } from '../../../app/routes';
import { HttpError } from '../../../shared/api/http';
import * as ticketsApi from '../api/ticketsApi';
import { ticketPageFixture } from '../api/ticketsFixtures';
import { TicketConcertPage } from './TicketConcertPage';

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

function renderPage() {
  const router = createMemoryRouter(
    [
      { path: routes.ticketPage, element: <TicketConcertPage /> },
      { path: routes.ticketApply, element: <p>apply</p> },
    ],
    { initialEntries: ['/t/8Kq2Zp'] },
  );
  render(<RouterProvider router={router} />);
  return router;
}

const applyButton = () => screen.getByRole('button', { name: /신청|남은 티켓/ });

describe('TicketConcertPage', () => {
  it('공연 정보를 보여주고 신청 버튼으로 신청 단계에 들어간다', async () => {
    const spy = vi.spyOn(ticketsApi, 'fetchTicketPage').mockResolvedValue(ticketPageFixture());
    const router = renderPage();

    await screen.findByRole('heading', { level: 1, name: '소음공장 합동공연' });
    expect(spy).toHaveBeenCalledWith('8Kq2Zp');
    expect(screen.getByText('15,000원')).toBeDefined();
    expect(screen.getByText('2026.10.10 (토) 23:59')).toBeDefined();

    fireEvent.click(applyButton());
    expect(router.state.location.pathname).toBe('/t/8Kq2Zp/apply');
    router.dispose();
  });

  it('셋리스트는 눌러야 펼쳐지고, 곡이 없는 팀은 펼칠 수 없다', async () => {
    vi.spyOn(ticketsApi, 'fetchTicketPage').mockResolvedValue(ticketPageFixture());
    const router = renderPage();

    await screen.findByRole('heading', { level: 1 });
    const toggles = screen.getAllByRole('button', { expanded: false });
    expect(toggles).toHaveLength(2);
    expect(screen.queryByText("Don't Look Back in Anger | Oasis")).toBeNull();
    fireEvent.click(toggles[0]);
    expect(toggles[0].getAttribute('aria-expanded')).toBe('true');
    expect(screen.getByText("Don't Look Back in Anger | Oasis")).toBeDefined();
    router.dispose();
  });

  it.each(['PAUSED', 'CLOSED'] as const)(
    '%s면 안내를 보여주고 신청 버튼을 끈다',
    async (status) => {
      vi.spyOn(ticketsApi, 'fetchTicketPage').mockResolvedValue(ticketPageFixture({ status }));
      const router = renderPage();

      await screen.findByRole('heading', { level: 1 });
      expect(screen.getByRole('status')).toBeDefined();
      expect((applyButton() as HTMLButtonElement).disabled).toBe(true);
      router.dispose();
    },
  );

  it('판매 중이어도 남은 수량이 없으면 신청할 수 없다', async () => {
    vi.spyOn(ticketsApi, 'fetchTicketPage').mockResolvedValue(
      ticketPageFixture({ remainingCount: 0 }),
    );
    const router = renderPage();

    await screen.findByRole('heading', { level: 1 });
    expect((applyButton() as HTMLButtonElement).disabled).toBe(true);
    router.dispose();
  });

  it('무료 공연은 가격 대신 무료를 보여준다', async () => {
    vi.spyOn(ticketsApi, 'fetchTicketPage').mockResolvedValue(
      ticketPageFixture({ price: null, free: true }),
    );
    const router = renderPage();

    expect(await screen.findByText('무료')).toBeDefined();
    router.dispose();
  });

  it('없는 링크(TICKET_001)는 찾을 수 없다고 안내한다', async () => {
    vi.spyOn(ticketsApi, 'fetchTicketPage').mockRejectedValue(
      new HttpError(404, { code: 'TICKET_001' }),
    );
    const router = renderPage();

    await screen.findByRole('heading', { level: 1 });
    expect(screen.queryByRole('button')).toBeNull();
    router.dispose();
  });

  it('불러오지 못하면 다시 시도할 수 있다', async () => {
    const spy = vi
      .spyOn(ticketsApi, 'fetchTicketPage')
      .mockRejectedValueOnce(new TypeError('Failed to fetch'))
      .mockResolvedValueOnce(ticketPageFixture());
    const router = renderPage();

    fireEvent.click(await screen.findByRole('button'));
    await screen.findByRole('heading', { level: 1, name: '소음공장 합동공연' });
    expect(spy).toHaveBeenCalledTimes(2);
    router.dispose();
  });
});
