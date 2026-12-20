import { cleanup, render } from '@testing-library/react';
import { afterEach, describe, expect, it } from 'vitest';
import { Skeleton } from './Skeleton';

afterEach(cleanup);

describe('Skeleton', () => {
  it('읽기 도구에서 숨긴 빈 요소 하나만 그리고, 넘긴 className을 더한다', () => {
    const { container } = render(<Skeleton className="extra" />);

    const hidden = container.querySelectorAll('[aria-hidden="true"]');
    expect(hidden).toHaveLength(1);
    expect(container.children).toHaveLength(1);
    expect(hidden[0].classList.contains('extra')).toBe(true);
    expect(hidden[0].childNodes).toHaveLength(0);
  });

  it('className을 넘기지 않아도 빈 클래스 이름을 남기지 않는다', () => {
    const { container } = render(<Skeleton />);

    const bone = container.querySelector('[aria-hidden="true"]');
    expect(bone?.className).not.toBe('');
    expect(bone?.className).not.toMatch(/undefined|\s/);
  });
});
