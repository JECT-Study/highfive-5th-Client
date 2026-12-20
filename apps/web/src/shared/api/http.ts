import { env } from '../config/env';

export class HttpError extends Error {
  public readonly status: number;
  public readonly body: unknown;

  constructor(status: number, body: unknown) {
    super(`HTTP ${status}`);
    this.name = 'HttpError';
    this.status = status;
    this.body = body;
  }

  /** 서버 오류 응답 `{ code: 'TICKET_001', ... }`의 code. 형식이 다르면 undefined */
  get code(): string | undefined {
    const body = this.body;
    if (typeof body !== 'object' || body === null || !('code' in body)) return undefined;
    return typeof body.code === 'string' ? body.code : undefined;
  }
}

function parseBody(text: string): unknown {
  if (!text) return null;
  try {
    return JSON.parse(text);
  } catch {
    return text;
  }
}

async function request<T>(path: string, init?: RequestInit): Promise<T> {
  const res = await fetch(`${env.apiBaseUrl}${path}`, {
    ...init,
    // 본문 없는 GET에 Content-Type: application/json이 붙으면 단순 요청이 아니게 되어 브라우저가 CORS 사전 요청을 보낼 수 있다
    headers:
      init?.body == null
        ? { Accept: 'application/json' }
        : { Accept: 'application/json', 'Content-Type': 'application/json' },
  });
  const body = parseBody(await res.text());
  if (!res.ok) throw new HttpError(res.status, body);
  return body as T;
}

export const http = {
  get<T>(path: string): Promise<T> {
    return request<T>(path);
  },
  post<T>(path: string, body: unknown): Promise<T> {
    return request<T>(path, { method: 'POST', body: JSON.stringify(body) });
  },
  put<T>(path: string, body: unknown): Promise<T> {
    return request<T>(path, { method: 'PUT', body: JSON.stringify(body) });
  },
};
