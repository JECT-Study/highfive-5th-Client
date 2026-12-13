import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { PasswordStep } from './PasswordStep';

afterEach(cleanup);

const pinLabel = () => screen.getByRole('img').getAttribute('aria-label');

describe('PasswordStep', () => {
  it('지우기는 마지막 숫자를 지우고, 확인 단계에서 비어 있으면 처음 값을 고친다', () => {
    const onComplete = vi.fn();
    render(<PasswordStep submitting={false} onComplete={onComplete} />);
    const press = (name: string) => fireEvent.click(screen.getByRole('button', { name }));

    press('1');
    press('2');
    press('지우기');
    expect(pinLabel()).toBe('4자리 중 1자리 입력');

    ['2', '3', '4'].forEach(press);
    expect(pinLabel()).toBe('4자리 중 0자리 입력');
    press('지우기');
    expect(pinLabel()).toBe('4자리 중 3자리 입력');
    press('5');
    ['1', '2', '3', '5'].forEach(press);
    expect(onComplete).toHaveBeenCalledWith('1235');
  });

  it('실제 키보드 숫자와 Backspace로도 입력한다', () => {
    const onComplete = vi.fn();
    render(<PasswordStep submitting={false} onComplete={onComplete} />);

    for (const key of ['9', '8', 'Backspace', '7', '6', '5', '9', '7', '6', '5']) {
      fireEvent.keyDown(document, { key });
    }
    expect(onComplete).toHaveBeenCalledWith('9765');
  });
});
