import { cleanup, render, screen } from '@testing-library/react';
import { afterEach, describe, expect, it } from 'vitest';
import { TextField } from './TextField';

afterEach(cleanup);

describe('TextField', () => {
  it('invalid면 aria-invalid를 달고, 아니면 달지 않는다', () => {
    const { rerender } = render(<TextField aria-label="이름" invalid />);
    const input = screen.getByRole('textbox', { name: '이름' });
    expect(input.getAttribute('aria-invalid')).toBe('true');

    rerender(<TextField aria-label="이름" />);
    expect(input.hasAttribute('aria-invalid')).toBe(false);
  });

  it('subtext를 그리고 aria-describedby로 잇는다 (V3 1959:20282)', () => {
    const { rerender } = render(<TextField aria-label="주소" subtext="상세주소" />);
    const input = screen.getByRole('textbox', { name: '주소' });
    const subtext = screen.getByText('상세주소');
    expect(input.getAttribute('aria-describedby')).toBe(subtext.id);

    rerender(<TextField aria-label="주소" />);
    const plain = screen.getByRole('textbox', { name: '주소' });
    expect(plain.hasAttribute('aria-describedby')).toBe(false);
  });

  it('search variant도 입력 속성을 그대로 전달한다 (V3 1701:13048)', () => {
    render(<TextField aria-label="검색" variant="search" defaultValue="소음공장" />);
    const input = screen.getByRole<HTMLInputElement>('textbox', { name: '검색' });
    expect(input.value).toBe('소음공장');
  });
});
