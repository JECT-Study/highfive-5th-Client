import { afterEach, describe, expect, it, vi } from 'vitest';
import { HttpError, http } from './http';

describe('http 요청 헤더', () => {
  const fetchMock = vi.fn();

  function sentHeaders(): Record<string, string> {
    const init = fetchMock.mock.calls[0]?.[1] as RequestInit;
    return init.headers as Record<string, string>;
  }

  async function call(run: () => Promise<unknown>) {
    fetchMock.mockResolvedValue(new Response('{}', { status: 200 }));
    vi.stubGlobal('fetch', fetchMock);
    await run();
  }

  afterEach(() => {
    fetchMock.mockReset();
    vi.unstubAllGlobals();
  });

  it('본문 없는 GET에는 Content-Type 없이 Accept만 보낸다', async () => {
    await call(() => http.get('/x'));
    expect(sentHeaders()).toEqual({ Accept: 'application/json' });
  });

  it('POST는 JSON Content-Type과 Accept를 보낸다', async () => {
    await call(() => http.post('/x', { a: 1 }));
    expect(sentHeaders()).toEqual({
      Accept: 'application/json',
      'Content-Type': 'application/json',
    });
  });

  it('PUT은 JSON Content-Type과 Accept를 보낸다', async () => {
    await call(() => http.put('/x', { a: 1 }));
    expect(sentHeaders()).toEqual({
      Accept: 'application/json',
      'Content-Type': 'application/json',
    });
  });
});

describe('HttpError.code', () => {
  it('서버 오류 응답의 code를 돌려준다', () => {
    expect(new HttpError(404, { status: 404, code: 'TICKET_001' }).code).toBe('TICKET_001');
  });

  it('code가 없거나 본문이 객체가 아니면 undefined', () => {
    expect(new HttpError(500, null).code).toBeUndefined();
    expect(new HttpError(502, 'Bad Gateway').code).toBeUndefined();
    expect(new HttpError(400, { code: 4 }).code).toBeUndefined();
  });
});
