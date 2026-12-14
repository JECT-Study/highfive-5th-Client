import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { BottomSheet } from './BottomSheet';

afterEach(cleanup);

describe('BottomSheet', () => {
  it('바깥 누르기와 Esc는 onClose를 부르고, 안쪽을 눌러도 닫지 않는다', () => {
    const onClose = vi.fn();
    render(
      <BottomSheet open label="취소 완료" onClose={onClose}>
        <p>내용</p>
      </BottomSheet>,
    );

    const sheet = screen.getByRole('dialog', { name: '취소 완료' });
    fireEvent.click(screen.getByText('내용'));
    expect(onClose).not.toHaveBeenCalled();

    fireEvent.keyDown(document, { key: 'Escape' });
    fireEvent.click(sheet.parentElement as HTMLElement);
    expect(onClose).toHaveBeenCalledTimes(2);
  });

  it('open이 false면 그리지 않는다', () => {
    render(
      <BottomSheet open={false} label="취소 완료" onClose={vi.fn()}>
        <p>내용</p>
      </BottomSheet>,
    );

    expect(screen.queryByRole('dialog')).toBeNull();
  });
});
