import { act, cleanup, fireEvent, render, screen } from '@testing-library/react';
import { createMemoryRouter, generatePath, RouterProvider, type RouteObject } from 'react-router';
import { afterEach, describe, expect, it, vi } from 'vitest';
import * as ticketsApi from '../features/tickets/api/ticketsApi';
import { bookingResultFixture, ticketPageFixture } from '../features/tickets/api/ticketsFixtures';
import { appRoutes } from './router';
import { routes } from './routes';

const routers: ReturnType<typeof createMemoryRouter>[] = [];

function renderAt(
  initialEntry: string | { pathname: string; state: unknown },
  table: RouteObject[] = appRoutes,
) {
  const router = createMemoryRouter(table, { initialEntries: [initialEntry] });
  routers.push(router);
  render(<RouterProvider router={router} />);
  return router;
}

/** 신청·조회 라우트의 실제 lazy 앞에 테스트가 여닫는 관문을 끼운다 */
function gateLazy(path: string, gate: () => Promise<void>) {
  const original = appRoutes.find((route) => route.path === path)?.lazy;
  if (typeof original !== 'function') throw new Error(`lazy route not found: ${path}`);
  return appRoutes.map((route) =>
    route.path === path ? { ...route, lazy: () => gate().then(() => original()) } : route,
  );
}

/** 보이는 main 안에 조작할 수 없는 골격 하나와 busy 없는 status 하나만 있다 */
function expectOneSkeletonAndStatus() {
  const main = screen.getByRole('main');
  expect(main.querySelectorAll(':scope > [aria-hidden="true"]')).toHaveLength(1);
  expect(main.querySelectorAll('button, a, input, select, textarea')).toHaveLength(0);
  const status = screen.getAllByRole('status');
  expect(status).toHaveLength(1);
  expect(status[0].getAttribute('aria-busy')).toBeNull();
  return main.querySelector(':scope > [aria-hidden="true"]');
}

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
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

  it('직접 연 조회 URL은 조각과 API를 기다리는 동안 골격 하나와 status 하나를 유지하고 완료되면 둘 다 치운다', async () => {
    let openChunk!: () => void;
    const chunk = new Promise<void>((resolve) => (openChunk = resolve));
    let respond!: (page: ReturnType<typeof ticketPageFixture>) => void;
    const response = new Promise<ReturnType<typeof ticketPageFixture>>(
      (resolve) => (respond = resolve),
    );
    const fetchTicketPage = vi.spyOn(ticketsApi, 'fetchTicketPage').mockReturnValue(response);
    const slug = '8Kq2Zp';

    renderAt(
      generatePath(routes.myTicket, { slug }),
      gateLazy(routes.myTicket, () => chunk),
    );
    expectOneSkeletonAndStatus();
    expect(fetchTicketPage).not.toHaveBeenCalled();

    openChunk();
    await vi.waitFor(() => expect(fetchTicketPage).toHaveBeenCalledWith(slug));
    const skeleton = expectOneSkeletonAndStatus();

    await act(async () => respond(ticketPageFixture()));
    await vi.waitFor(() => expect(document.querySelectorAll('input')).toHaveLength(2));
    expect(screen.queryByRole('status')).toBeNull();
    expect(skeleton?.isConnected).toBe(false);
  });

  it('조각을 받은 뒤 조회 API가 실패하면 오류를 보이고, 누를 때만 다시 조회하며 대기 중 골격 하나와 status 하나를 유지한다', async () => {
    let respond!: (page: ReturnType<typeof ticketPageFixture>) => void;
    const response = new Promise<ReturnType<typeof ticketPageFixture>>(
      (resolve) => (respond = resolve),
    );
    const fetchTicketPage = vi
      .spyOn(ticketsApi, 'fetchTicketPage')
      .mockRejectedValueOnce(new Error('network'))
      .mockReturnValueOnce(response);

    renderAt(generatePath(routes.myTicket, { slug: '8Kq2Zp' }));

    const retry = await screen.findByRole('button');
    expect(screen.queryByRole('status')).toBeNull();
    expect(screen.getByRole('main').querySelector(':scope > [aria-hidden="true"]')).toBeNull();
    expect(fetchTicketPage).toHaveBeenCalledTimes(1);

    fireEvent.click(retry);
    await vi.waitFor(() => expect(fetchTicketPage).toHaveBeenCalledTimes(2));
    const skeleton = expectOneSkeletonAndStatus();

    await act(async () => respond(ticketPageFixture()));
    await vi.waitFor(() => expect(document.querySelectorAll('input')).toHaveLength(2));
    expect(screen.queryByRole('status')).toBeNull();
    expect(skeleton?.isConnected).toBe(false);
    expect(fetchTicketPage).toHaveBeenCalledTimes(2);
  });

  it.each([routes.ticketApply, routes.myTicket])(
    '%s 조각을 받지 못하면(직접 열기) 다시 불러오기 버튼을 주고, 누르기 전에는 새로고침하지 않는다',
    async (path) => {
      const reload = vi.fn();
      vi.stubGlobal('location', { ...window.location, reload });
      const fetchTicketPage = vi.spyOn(ticketsApi, 'fetchTicketPage');
      const router = renderAt(
        generatePath(path, { slug: '8Kq2Zp' }),
        gateLazy(path, () => Promise.reject(new Error('chunk'))),
      );

      const retry = await screen.findByRole('button');
      expect(screen.getByRole('heading', { level: 1 })).toBeDefined();
      expect(screen.queryByRole('status')).toBeNull();
      expect(screen.getByRole('main').querySelector('div[aria-hidden="true"]')).toBeNull();
      expect(router.state.errors).not.toBeNull();
      expect(reload).not.toHaveBeenCalled();

      fireEvent.click(retry);
      expect(reload).toHaveBeenCalledTimes(1);
      expect(fetchTicketPage).not.toHaveBeenCalled();
    },
  );

  it('앱 안에서 신청 조각을 못 받아도 다시 불러오기 버튼을 준다', async () => {
    vi.spyOn(ticketsApi, 'fetchTicketPage').mockResolvedValue(ticketPageFixture());
    const router = renderAt(
      generatePath(routes.ticketPage, { slug: '8Kq2Zp' }),
      gateLazy(routes.ticketApply, () => Promise.reject(new Error('chunk'))),
    );
    await screen.findByRole('heading', { level: 1 });

    await act(() => router.navigate(generatePath(routes.ticketApply, { slug: '8Kq2Zp' })));

    expect(await screen.findByRole('button')).toBeDefined();
    expect(router.state.errors).not.toBeNull();
  });

  it.each([
    ['공연 페이지', routes.ticketPage, undefined],
    [
      '완료 화면',
      routes.ticketComplete,
      { result: bookingResultFixture(), performDate: '2026-10-12', startTime: '19:00:00' },
    ],
  ])(
    '%s에서 조회로 이동하는 동안 대기 안내를 보이고 원래 화면은 유지한다',
    async (_name, from, state) => {
      const fetchTicketPage = vi
        .spyOn(ticketsApi, 'fetchTicketPage')
        .mockResolvedValue(ticketPageFixture());
      const slug = '8Kq2Zp';
      let open!: () => void;
      const gate = new Promise<void>((resolve) => (open = resolve));
      const router = renderAt(
        { pathname: generatePath(from, { slug }), state },
        gateLazy(routes.myTicket, () => gate),
      );
      await vi.waitFor(() => expect(screen.queryAllByRole('button').length).toBeGreaterThan(0));
      const source = screen.getAllByRole('button')[0];
      expect(screen.queryByRole('status')).toBeNull();
      const fetchCount = fetchTicketPage.mock.calls.length;

      let navigation!: Promise<void>;
      act(() => {
        navigation = router.navigate(generatePath(routes.myTicket, { slug }));
      });

      expect(await screen.findByRole('status')).toBeDefined();
      const skeleton = expectOneSkeletonAndStatus();
      expect(screen.queryAllByRole('button')).toHaveLength(0);
      expect(source.isConnected).toBe(true);

      await act(async () => {
        open();
        await navigation;
      });
      await vi.waitFor(() => expect(document.querySelectorAll('input')).toHaveLength(2));
      expect(screen.queryByRole('status')).toBeNull();
      expect(skeleton?.isConnected).toBe(false);
      expect(fetchTicketPage.mock.calls.length).toBeGreaterThan(fetchCount);
    },
  );

  it('이동이 취소되면 원래 화면이 다시 마운트되거나 다시 조회하지 않고 돌아온다', async () => {
    const fetchTicketPage = vi
      .spyOn(ticketsApi, 'fetchTicketPage')
      .mockResolvedValue(ticketPageFixture());
    const slug = '8Kq2Zp';
    const concertPath = generatePath(routes.ticketPage, { slug });
    const router = renderAt(
      concertPath,
      gateLazy(routes.ticketApply, () => new Promise<void>(() => {})),
    );
    const heading = await screen.findByRole('heading', { level: 1 });
    const fetchCount = fetchTicketPage.mock.calls.length;

    act(() => {
      void router.navigate(generatePath(routes.ticketApply, { slug }));
    });
    expect(await screen.findByRole('status')).toBeDefined();
    const skeleton = expectOneSkeletonAndStatus();
    expect(heading.isConnected).toBe(true);
    await act(() => router.navigate(concertPath));

    expect(screen.queryByRole('status')).toBeNull();
    expect(skeleton?.isConnected).toBe(false);
    expect(screen.getByRole('heading', { level: 1 })).toBe(heading);
    expect(fetchTicketPage).toHaveBeenCalledTimes(fetchCount);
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
