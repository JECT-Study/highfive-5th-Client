import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { createMemoryRouter, RouterProvider } from 'react-router';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { routes } from '../../../app/routes';
import { HttpError } from '../../../shared/api/http';
import * as ticketsApi from '../api/ticketsApi';
import { myTicketFixture, ticketPageFixture } from '../api/ticketsFixtures';
import { MyTicketPage } from './MyTicketPage';

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

function renderMyTicket() {
  vi.spyOn(ticketsApi, 'fetchTicketPage').mockResolvedValue(ticketPageFixture());
  const router = createMemoryRouter(
    [
      { path: routes.ticketPage, element: <p>concert</p> },
      { path: routes.myTicket, element: <MyTicketPage /> },
    ],
    { initialEntries: ['/t/8Kq2Zp', '/t/8Kq2Zp/my'], initialIndex: 1 },
  );
  render(<RouterProvider router={router} />);
  return router;
}

const submitButton = () => screen.getByRole('button', { name: /내 티켓 보기|다시 시도/ });
const pinInput = () => screen.getByLabelText('비밀번호 4자리') as HTMLInputElement;

async function fillForm(phone = '01012345678', pin = '1234') {
  fireEvent.change(await screen.findByPlaceholderText('010-0000-0000'), {
    target: { value: phone },
  });
  fireEvent.change(pinInput(), { target: { value: pin } });
}

describe('MyTicketPage', () => {
  it('번호와 비밀번호 4자리를 모두 넣어야 조회할 수 있고, 비밀번호는 숫자만 받는다', async () => {
    renderMyTicket();

    fireEvent.change(await screen.findByPlaceholderText('010-0000-0000'), {
      target: { value: '01012345678' },
    });
    expect((screen.getByPlaceholderText('010-0000-0000') as HTMLInputElement).value).toBe(
      '010-1234-5678',
    );
    fireEvent.change(pinInput(), { target: { value: '12a' } });
    expect(pinInput().value).toBe('12');
    expect((submitButton() as HTMLButtonElement).disabled).toBe(true);

    fireEvent.change(pinInput(), { target: { value: '1234' } });
    expect((submitButton() as HTMLButtonElement).disabled).toBe(false);
  });

  it('입금 대기면 입금 정보를 보여 주고 QR은 보여 주지 않는다', async () => {
    const fetchMyTicket = vi.spyOn(ticketsApi, 'fetchMyTicket').mockResolvedValue(
      myTicketFixture({
        status: 'PAYMENT_PENDING',
        tickets: [],
        account: {
          bankName: '국민은행',
          accountNumber: '123456-78-901234',
          accountHolder: '조하은',
        },
      }),
    );
    renderMyTicket();
    await fillForm();
    fireEvent.click(submitButton());

    expect(await screen.findByText('입금 확인을 기다리고 있어요')).toBeTruthy();
    expect(fetchMyTicket).toHaveBeenCalledWith('8Kq2Zp', {
      phone: '010-1234-5678',
      password: '1234',
    });
    expect(screen.getByText('입금 대기')).toBeTruthy();
    expect(screen.getByText('국민은행 123456-78-901234')).toBeTruthy();
    expect(screen.getByText('30,000원')).toBeTruthy();
    expect(screen.queryByRole('img', { name: /입장 QR/ })).toBeNull();
  });

  it('번호 또는 비밀번호가 틀리면 칸을 빨갛게 하고, 다시 시도는 비밀번호만 지운다', async () => {
    vi.spyOn(ticketsApi, 'fetchMyTicket').mockRejectedValue(
      new HttpError(401, { code: 'BOOKING_007' }),
    );
    renderMyTicket();
    await fillForm();
    fireEvent.click(submitButton());

    expect(await screen.findByRole('alert')).toBeTruthy();
    expect(pinInput().getAttribute('aria-invalid')).toBe('true');
    expect(submitButton().textContent).toBe('다시 시도');

    fireEvent.click(submitButton());
    expect(pinInput().value).toBe('');
    expect(screen.queryByRole('alert')).toBeNull();
    expect((screen.getByPlaceholderText('010-0000-0000') as HTMLInputElement).value).toBe(
      '010-1234-5678',
    );
  });

  it('5번 틀려 잠기면 잠김 안내를 보여 준다', async () => {
    vi.spyOn(ticketsApi, 'fetchMyTicket').mockRejectedValue(
      new HttpError(429, { code: 'BOOKING_022' }),
    );
    renderMyTicket();
    await fillForm();
    fireEvent.click(submitButton());

    expect((await screen.findByRole('alert')).textContent).toContain('30분');
    expect(submitButton().textContent).toBe('내 티켓 보기');
  });

  it('신청 기록이 없으면 예매 기록 없음 화면을 보여 준다', async () => {
    vi.spyOn(ticketsApi, 'fetchMyTicket').mockRejectedValue(
      new HttpError(404, { code: 'BOOKING_006' }),
    );
    renderMyTicket();
    await fillForm();
    fireEvent.click(submitButton());

    expect(await screen.findByText('예매 기록이 없어요')).toBeTruthy();
  });

  it('요청 중에는 같은 조회를 다시 보내지 않는다', async () => {
    let resolve: (ticket: ticketsApi.MyTicket) => void = () => {};
    const fetchMyTicket = vi
      .spyOn(ticketsApi, 'fetchMyTicket')
      .mockReturnValue(new Promise((done) => (resolve = done)));
    renderMyTicket();
    await fillForm();
    fireEvent.click(submitButton());
    fireEvent.submit(pinInput().form as HTMLFormElement);

    expect(fetchMyTicket).toHaveBeenCalledTimes(1);
    resolve(myTicketFixture());
    expect(await screen.findByText('티켓 1 / 2')).toBeTruthy();
  });

  it('입금 완료면 1매당 QR을 옆으로 넘겨 보고, 처음·끝에서는 더 넘기지 않는다', async () => {
    vi.spyOn(ticketsApi, 'fetchMyTicket').mockResolvedValue(myTicketFixture());
    renderMyTicket();
    await fillForm();
    fireEvent.click(submitButton());

    expect(await screen.findByRole('img', { name: '티켓 1 입장 QR' })).toBeTruthy();
    expect(screen.getByText('입금 완료')).toBeTruthy();
    expect(screen.getByText('0 / 2명')).toBeTruthy();
    const prev = screen.getByRole('button', { name: '이전 티켓' }) as HTMLButtonElement;
    const next = screen.getByRole('button', { name: '다음 티켓' }) as HTMLButtonElement;
    expect(prev.disabled).toBe(true);

    fireEvent.click(next);
    expect(screen.getByText('티켓 2 / 2')).toBeTruthy();
    expect(screen.getByRole('img', { name: '티켓 2 입장 QR' })).toBeTruthy();
    expect(next.disabled).toBe(true);
  });

  it('입장한 티켓은 입장 시각을 보여 주고, 모두 입장하면 모두 입장했다고 알린다', async () => {
    const entered = { qrToken: 'qr-token-1', entered: true, enteredAt: '2026-10-12T18:42:00' };
    const waiting = { qrToken: 'qr-token-2', entered: false, enteredAt: null };
    const fetchMyTicket = vi
      .spyOn(ticketsApi, 'fetchMyTicket')
      .mockResolvedValueOnce(myTicketFixture({ tickets: [entered, waiting], enteredCount: 1 }));
    renderMyTicket();
    await fillForm();
    fireEvent.click(submitButton());

    expect(await screen.findByText('1번 티켓은 입장했어요')).toBeTruthy();
    expect(screen.getByText('10.12 18:42 입장')).toBeTruthy();
    expect(screen.getByText('일행은 옆으로 넘겨 다음 QR을 보여주세요')).toBeTruthy();
    expect(screen.queryByRole('button', { name: '이미지 저장' })).toBeNull();

    fetchMyTicket.mockResolvedValueOnce(
      myTicketFixture({
        status: 'ENTERED',
        tickets: [entered, { ...waiting, entered: true, enteredAt: '2026-10-12T18:43:00' }],
        enteredCount: 2,
      }),
    );
    fireEvent.click(screen.getByRole('button', { name: '뒤로' }));
    fireEvent.change(pinInput(), { target: { value: '1234' } });
    fireEvent.click(submitButton());

    expect(await screen.findByText('2매 모두 입장했어요')).toBeTruthy();
    expect(screen.getByText('2 / 2명')).toBeTruthy();
  });

  it('티켓 화면에서 뒤로 가면 비밀번호를 지운 조회 화면으로 돌아간다', async () => {
    vi.spyOn(ticketsApi, 'fetchMyTicket').mockResolvedValue(myTicketFixture());
    renderMyTicket();
    await fillForm();
    fireEvent.click(submitButton());
    await screen.findByText('티켓 1 / 2');

    fireEvent.click(screen.getByRole('button', { name: '뒤로' }));
    expect(pinInput().value).toBe('');
    expect((submitButton() as HTMLButtonElement).disabled).toBe(true);
  });
});
