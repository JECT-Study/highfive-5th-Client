import { act, cleanup, fireEvent, render, screen, within } from '@testing-library/react';
import { createMemoryRouter, RouterProvider } from 'react-router';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { routes } from '../../../app/routes';
import { HttpError } from '../../../shared/api/http';
import * as ticketsApi from '../api/ticketsApi';
import { ticketPageFixture } from '../api/ticketsFixtures';
import { MyTicketPage } from '../pages/MyTicketPage';

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.useRealTimers();
});

function renderReset() {
  vi.spyOn(ticketsApi, 'fetchTicketPage').mockResolvedValue(ticketPageFixture());
  const router = createMemoryRouter([{ path: routes.myTicket, element: <MyTicketPage /> }], {
    initialEntries: ['/t/8Kq2Zp/my'],
  });
  render(<RouterProvider router={router} />);
  return router;
}

const phoneInput = () => screen.getByLabelText('휴대폰 번호') as HTMLInputElement;
const codeInput = () => screen.getByLabelText('인증번호 6자리') as HTMLInputElement;
const button = (name: string) => screen.getByRole('button', { name }) as HTMLButtonElement;

async function openReset(phone = '01012345678') {
  fireEvent.change(await screen.findByPlaceholderText('010-0000-0000'), {
    target: { value: phone },
  });
  fireEvent.click(screen.getByRole('button', { name: '비밀번호를 잊으셨나요?' }));
}

async function sendCode() {
  fireEvent.click(button('인증번호 받기'));
  await screen.findByLabelText('인증번호 6자리');
}

function typePin(pin: string) {
  for (const digit of pin) fireEvent.click(screen.getByRole('button', { name: digit }));
}

describe('PasswordResetFlow', () => {
  it('문자 인증 후 새 비밀번호를 두 번 입력하면 바꾸고, 조회 화면에 번호를 채워 돌아간다', async () => {
    const requestResetCode = vi.spyOn(ticketsApi, 'requestResetCode').mockResolvedValue();
    const verifyResetCode = vi.spyOn(ticketsApi, 'verifyResetCode').mockResolvedValue('reset-1');
    const resetPassword = vi.spyOn(ticketsApi, 'resetPassword').mockResolvedValue();
    renderReset();
    await openReset();

    expect(phoneInput().value).toBe('010-1234-5678');
    await sendCode();
    expect(requestResetCode).toHaveBeenCalledWith('8Kq2Zp', '010-1234-5678');
    expect(phoneInput().disabled).toBe(true);
    expect(screen.getByText('3:00')).toBeTruthy();
    expect(button('확인').disabled).toBe(true);

    fireEvent.change(codeInput(), { target: { value: '73 05 16a' } });
    expect(codeInput().value).toBe('730516');
    fireEvent.click(button('확인'));

    expect(await screen.findByText('본인 인증이 완료됐어요')).toBeTruthy();
    expect(verifyResetCode).toHaveBeenCalledWith('8Kq2Zp', '010-1234-5678', '730516');
    typePin('4829');
    typePin('4829');

    expect(await screen.findByText(/비밀번호를 바꿨어요/)).toBeTruthy();
    expect(resetPassword).toHaveBeenCalledWith('8Kq2Zp', {
      resetToken: 'reset-1',
      password: '4829',
      passwordConfirm: '4829',
    });
    expect((screen.getByPlaceholderText('010-0000-0000') as HTMLInputElement).value).toBe(
      '010-1234-5678',
    );
    expect((screen.getByLabelText('비밀번호 4자리') as HTMLInputElement).value).toBe('');
  });

  it('신청 내역이 없는 번호면 번호 칸을 빨갛게 하고 안내한다', async () => {
    vi.spyOn(ticketsApi, 'requestResetCode').mockRejectedValue(
      new HttpError(404, { code: 'BOOKING_014' }),
    );
    renderReset();
    await openReset();
    fireEvent.click(button('인증번호 받기'));

    expect((await screen.findByRole('alert')).textContent).toContain('신청한 내역이 없어요');
    expect(phoneInput().getAttribute('aria-invalid')).toBe('true');
    expect(screen.queryByLabelText('인증번호 6자리')).toBeNull();
  });

  it('인증번호가 틀리면 안내하고 비밀번호 화면으로 넘어가지 않는다', async () => {
    vi.spyOn(ticketsApi, 'requestResetCode').mockResolvedValue();
    vi.spyOn(ticketsApi, 'verifyResetCode').mockRejectedValue(
      new HttpError(400, { code: 'BOOKING_016' }),
    );
    renderReset();
    await openReset();
    await sendCode();
    fireEvent.change(codeInput(), { target: { value: '000000' } });
    fireEvent.click(button('확인'));

    expect((await screen.findByRole('alert')).textContent).toContain('인증번호가 맞지 않아요');
    expect(screen.queryByText('본인 인증이 완료됐어요')).toBeNull();
  });

  it('3분이 지나면 확인을 끄고 인증번호를 다시 받게 한다', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    vi.spyOn(ticketsApi, 'requestResetCode').mockResolvedValue();
    renderReset();
    await openReset();
    await sendCode();
    fireEvent.change(codeInput(), { target: { value: '730516' } });
    expect(button('확인').disabled).toBe(false);

    act(() => {
      vi.advanceTimersByTime(3 * 60 * 1000);
    });

    expect(screen.getByText('0:00')).toBeTruthy();
    expect(button('확인').disabled).toBe(true);
    expect(screen.getByRole('alert').textContent).toContain('다시 받아 주세요');
    expect(button('다시 받기').disabled).toBe(false);
  });

  it('인증 후 시간이 지나 새 비밀번호를 저장하지 못하면 처음부터 다시 인증하게 한다', async () => {
    vi.spyOn(ticketsApi, 'requestResetCode').mockResolvedValue();
    vi.spyOn(ticketsApi, 'verifyResetCode').mockResolvedValue('reset-1');
    vi.spyOn(ticketsApi, 'resetPassword').mockRejectedValue(
      new HttpError(400, { code: 'BOOKING_018' }),
    );
    renderReset();
    await openReset();
    await sendCode();
    fireEvent.change(codeInput(), { target: { value: '730516' } });
    fireEvent.click(button('확인'));
    await screen.findByText('본인 인증이 완료됐어요');
    typePin('4829');
    typePin('4829');

    expect((await screen.findByRole('alert')).textContent).toContain('처음부터 다시 인증해 주세요');
    expect(button('인증번호 받기')).toBeTruthy();
    expect(phoneInput().disabled).toBe(false);
  });

  it('주최자에게 문의하기는 등록된 전화번호와 링크를 시트로 보여 준다', async () => {
    renderReset();
    await openReset();
    fireEvent.click(button('인증이 안 되나요? 주최자에게 문의하기'));

    const sheet = screen.getByRole('dialog', { name: '주최 측에 문의하기' });
    expect(within(sheet).getByText('010-1234-5678')).toBeTruthy();
    const open = within(sheet).getByRole('link', { name: '열기' });
    expect(open.getAttribute('href')).toBe('https://open.kakao.com/o/soeum');
    expect(open.getAttribute('target')).toBe('_blank');
    fireEvent.click(within(sheet).getByRole('button', { name: '닫기' }));
    expect(screen.queryByRole('dialog')).toBeNull();
  });

  it('뒤로 가면 티켓 조회 화면으로 돌아간다', async () => {
    renderReset();
    await openReset();
    fireEvent.click(button('뒤로'));

    expect(screen.getByRole('button', { name: '내 티켓 보기' })).toBeTruthy();
  });
});
