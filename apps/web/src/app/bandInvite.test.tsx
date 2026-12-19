import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react';
import { createMemoryRouter, RouterProvider } from 'react-router';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { appRoutes } from './router';
import { routes } from './routes';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

function openInvite(path: string) {
  const router = createMemoryRouter(appRoutes, { initialEntries: [path] });
  render(<RouterProvider router={router} />);
  return router;
}

describe('밴드 초대 링크', () => {
  it('방 코드를 대문자로 맞추고 직접 누를 수 있는 앱 링크와 공식 스토어만 제공한다', () => {
    const fetch = vi.fn();
    vi.stubGlobal('fetch', fetch);
    const router = openInvite('/invite/4z4f?redirect=https://example.org#ABCD');
    expect(router.state.matches.at(-1)?.route.path).toBe(routes.bandInvite);
    expect(screen.getByText('4Z4F')).toBeDefined();
    const links = screen.getAllByRole('link');
    expect(links.map((link) => link.getAttribute('href'))).toEqual([
      'highfive://app/invite/4Z4F',
      'https://apps.apple.com/kr/app/id6827804884',
      'https://play.google.com/store/apps/details?id=com.ject.highfive',
    ]);
    expect(links.every((link) => !link.hasAttribute('target'))).toBe(true);
    expect(fetch).not.toHaveBeenCalled();
    router.dispose();
  });

  it.each([
    '/invite',
    '/invite/ABC',
    '/invite/ＡＢＣＤ',
    '/invite/AB12/CD34',
    '/invite/a%2Fb1',
    '/invite/ABCD0',
  ])('%s 경로는 다른 코드로 바꾸거나 앱을 열지 않는다', (path) => {
    const router = openInvite(path);
    expect(screen.getByRole('heading', { level: 1 })).toBeDefined();
    expect(screen.queryByRole('button')).toBeNull();
    expect(screen.queryByRole('link')).toBeNull();
    router.dispose();
  });

  it('복사 버튼은 코드만 클립보드로 보내고 결과를 알린다', async () => {
    const writeText = vi.fn().mockResolvedValue(undefined);
    vi.stubGlobal('navigator', { clipboard: { writeText } });
    const router = openInvite('/invite/ab12');
    expect(writeText).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole('button'));
    expect(writeText).toHaveBeenCalledWith('AB12');
    await waitFor(() => expect(screen.getByRole('status').textContent).toBeTruthy());
    router.dispose();
  });

  it('브라우저가 복사를 막아도 코드를 직접 확인할 수 있다', async () => {
    vi.stubGlobal('navigator', {
      clipboard: { writeText: vi.fn().mockRejectedValue(new Error()) },
    });
    const router = openInvite('/invite/AB12');
    fireEvent.click(screen.getByRole('button'));
    await waitFor(() => expect(screen.getByRole('status').textContent).toContain('직접'));
    expect(screen.getByText('AB12')).toBeDefined();
    router.dispose();
  });
});
