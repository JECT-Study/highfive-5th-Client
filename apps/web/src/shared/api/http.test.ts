import { describe, expect, it } from 'vitest';
import { HttpError } from './http';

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
