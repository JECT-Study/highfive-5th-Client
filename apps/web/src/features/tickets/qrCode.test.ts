import { describe, expect, it } from 'vitest';
import { qrPath } from './qrCode';

describe('qrPath', () => {
  it('같은 토큰은 같은 QR, 다른 토큰은 다른 QR을 그린다', () => {
    const first = qrPath('qr-token-1');

    expect(first.size).toBeGreaterThan(20);
    expect(first.path.startsWith('M')).toBe(true);
    expect(qrPath('qr-token-1')).toEqual(first);
    expect(qrPath('qr-token-2').path).not.toBe(first.path);
  });
});
