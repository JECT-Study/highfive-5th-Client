import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { PageStatus } from './PageStatus';
import hidden from '../../../shared/ui/visuallyHidden.module.css';

afterEach(cleanup);

describe('PageStatus', () => {
  it('읽는 중에 골격을 넘기면 busy 없는 status 하나는 읽기 도구에만 두고 골격을 그 밖에 그린다', () => {
    render(
      <PageStatus
        state={{ status: 'loading' }}
        onRetry={vi.fn()}
        skeleton={<div id="skeleton-probe" aria-hidden="true" />}
      />,
    );

    const statuses = screen.getAllByRole('status');
    expect(statuses).toHaveLength(1);
    expect(statuses[0].hasAttribute('aria-busy')).toBe(false);
    expect(statuses[0].textContent?.trim()).not.toBe('');
    expect(statuses[0].classList.contains(hidden.visuallyHidden)).toBe(true);
    const skeleton = document.getElementById('skeleton-probe');
    expect(skeleton).not.toBeNull();
    expect(statuses[0].contains(skeleton)).toBe(false);
  });

  it('읽는 중에 골격이 없으면 지금처럼 status 안에 안내를 보인다', () => {
    const { container } = render(<PageStatus state={{ status: 'loading' }} onRetry={vi.fn()} />);

    const status = screen.getByRole('status');
    expect(status.textContent?.trim()).not.toBe('');
    expect(status.classList.contains(hidden.visuallyHidden)).toBe(false);
    expect(container.querySelector('[aria-hidden="true"]')).toBeNull();
  });

  it('오류에서 다시 시도를 누르면 onRetry를 한 번 부른다', () => {
    const onRetry = vi.fn();
    render(<PageStatus state={{ status: 'error' }} onRetry={onRetry} />);

    fireEvent.click(screen.getByRole('button'));
    expect(onRetry).toHaveBeenCalledTimes(1);
  });
});
