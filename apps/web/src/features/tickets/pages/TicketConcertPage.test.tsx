import { act, cleanup, fireEvent, render, screen } from '@testing-library/react';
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
  it('숫자로 저장된 주최 측 전화번호는 읽기 쉽게 보이고 통화 대상은 유지한다', async () => {
    const page = ticketPageFixture();
    page.contact.phone = '0200000000';
    vi.spyOn(ticketsApi, 'fetchTicketPage').mockResolvedValue(page);
    const router = renderPage();

    await screen.findByRole('heading', { level: 1 });
    const link = screen.getByRole('link', { name: '02-0000-0000' });
    expect(link.getAttribute('href')).toBe('tel:' + page.contact.phone);
    router.dispose();
  });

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

  it('지역 정보가 없어도 장소명과 지도 검색 주소는 유지한다', async () => {
    const page = ticketPageFixture();
    const { place, address } = page.concert;
    page.concert.region = null;
    vi.spyOn(ticketsApi, 'fetchTicketPage').mockResolvedValue(page);
    const router = renderPage();

    await screen.findByRole('heading', { level: 1 });
    expect(screen.getByText(String(place))).toBeDefined();
    expect(screen.getByText([place, address].join(' | '))).toBeDefined();
    expect(screen.getByRole('link', { name: /지도/ }).getAttribute('href')).toContain(
      encodeURIComponent(String(address)),
    );
    router.dispose();
  });

  it('공백이나 빈 장소 정보는 구분자와 지도 링크를 남기지 않는다', async () => {
    const page = ticketPageFixture();
    Object.assign(page.concert, { region: ' ', place: null, address: null });
    vi.spyOn(ticketsApi, 'fetchTicketPage').mockResolvedValue(page);
    const router = renderPage();

    await screen.findByRole('heading', { level: 1 });
    expect(screen.queryByRole('link', { name: /지도/ })).toBeNull();
    expect(screen.queryByText(/null|undefined|^\s*\||\|\s*$/)).toBeNull();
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

  it('공연 정보를 받기 전에는 busy 없는 안내 하나와 조작할 수 없는 골격을 보이고, 받으면 골격을 치운다', async () => {
    let resolve!: (page: ticketsApi.TicketPage) => void;
    vi.spyOn(ticketsApi, 'fetchTicketPage').mockReturnValue(
      new Promise<ticketsApi.TicketPage>((done) => (resolve = done)),
    );
    const router = renderPage();

    const statuses = screen.getAllByRole('status');
    expect(statuses).toHaveLength(1);
    expect(statuses[0].hasAttribute('aria-busy')).toBe(false);
    const skeleton = screen.getByRole('main').querySelector(':scope > [aria-hidden="true"]');
    expect(skeleton).not.toBeNull();
    expect(skeleton?.querySelector('a, button, input, select, textarea, [tabindex]')).toBeNull();

    await act(async () => resolve(ticketPageFixture()));

    expect(skeleton?.isConnected).toBe(false);
    expect(statuses[0].isConnected).toBe(false);
    expect(screen.getByRole('heading', { level: 1 })).toBeDefined();
    router.dispose();
  });
});
