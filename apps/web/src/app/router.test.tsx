import { cleanup, render, screen } from '@testing-library/react';
import { createMemoryRouter, generatePath, RouterProvider } from 'react-router';
import { afterEach, describe, expect, it, vi } from 'vitest';
import * as ticketsApi from '../features/tickets/api/ticketsApi';
import { ticketPageFixture } from '../features/tickets/api/ticketsFixtures';
import { appRoutes } from './router';
import { routes } from './routes';

const routers: ReturnType<typeof createMemoryRouter>[] = [];

function renderAt(path: string) {
  const router = createMemoryRouter(appRoutes, { initialEntries: [path] });
  routers.push(router);
  render(<RouterProvider router={router} />);
  return router;
}

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  for (const router of routers.splice(0)) router.dispose();
});

describe('app router', () => {
  it('/ 는 /notices 로 보내고 h1 제목을 그린다', async () => {
    const router = renderAt(routes.home);

    await screen.findByRole('heading');
    expect(router.state.location.pathname).toBe(routes.notices);
    expect(screen.getByRole('heading', { level: 1 })).toBeDefined();
  });

  it('없는 경로는 NotFoundPage로 보내고 처음으로 가는 링크를 준다', async () => {
    const router = renderAt('/no-such-page');

    const link = await screen.findByRole('link');
    expect(link.getAttribute('href')).toBe(routes.home);
    expect(router.state.matches.at(-1)?.route.path).toBe(routes.notFound);
  });

  it('직접 연 조회 URL은 즉시 대기 안내를 보이고 조각이 로드되면 화면을 그린다', async () => {
    const fetchTicketPage = vi
      .spyOn(ticketsApi, 'fetchTicketPage')
      .mockResolvedValue(ticketPageFixture());
    const slug = '8Kq2Zp';

    const router = renderAt(`${generatePath(routes.myTicket, { slug })}?from=qr`);

    expect(screen.getByRole('status')).toBeDefined();
    expect(router.state.initialized).toBe(false);
    expect(fetchTicketPage).not.toHaveBeenCalled();
    expect(document.querySelector('input')).toBeNull();

    await vi.waitFor(() => expect(router.state.initialized).toBe(true));
    await vi.waitFor(() => expect(document.querySelectorAll('input')).toHaveLength(2));
    expect(screen.queryByRole('status')).toBeNull();
    expect(fetchTicketPage).toHaveBeenCalledWith(slug);
    expect(router.state.location.pathname).toBe(generatePath(routes.myTicket, { slug }));
    expect(router.state.location.search).toBe('?from=qr');
    expect(router.state.matches.at(-1)?.route.path).toBe(routes.myTicket);
  });

  it('신청·조회만 lazy이고 완료·공연 라우트는 정적 element를 가진다', () => {
    const find = (path: string) => appRoutes.find((route) => route.path === path);
    for (const path of [routes.ticketApply, routes.myTicket]) {
      expect(find(path)?.lazy).toBeTypeOf('function');
    }
    for (const path of [routes.ticketComplete, routes.ticketPage]) {
      expect(find(path)?.element).toBeDefined();
      expect(find(path)?.lazy).toBeUndefined();
    }
  });
});
