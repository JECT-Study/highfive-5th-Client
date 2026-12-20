import { act, cleanup, fireEvent, render, screen } from '@testing-library/react';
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

function renderMyTicket(
  page: ticketsApi.TicketPage | Promise<ticketsApi.TicketPage> = ticketPageFixture(),
) {
  vi.spyOn(ticketsApi, 'fetchTicketPage').mockReturnValue(Promise.resolve(page));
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
  it('번호 가운데를 고칠 때 커서가 끝으로 이동하지 않고 자동 구분자를 건너뛴다', async () => {
    const router = renderMyTicket();
    const field = await screen.findByRole<HTMLInputElement>('textbox', { name: /휴대폰/ });
    fireEvent.change(field, { target: { value: '+82 10 1234 5678' } });
    expect(field.value).toBe('010-1234-5678');
    fireEvent.input(field, {
      target: { value: '010-124-5678', selectionStart: 6, selectionEnd: 6 },
      inputType: 'deleteContentBackward',
    });
    expect(field.value).toBe('010-1245-678');
    expect(field.selectionStart).toBe(6);
    fireEvent.input(field, {
      target: { value: '0101245-678', selectionStart: 3, selectionEnd: 3 },
      inputType: 'deleteContentForward',
    });
    expect(field.selectionStart).toBe(4);
    router.dispose();
  });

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

  it('공연 정보를 받기 전에는 busy 없는 안내 하나와 조작할 수 없는 폼 골격을 보이고, 받으면 골격을 치운다', async () => {
    let resolve!: (page: ticketsApi.TicketPage) => void;
    const router = renderMyTicket(new Promise<ticketsApi.TicketPage>((done) => (resolve = done)));

    const statuses = screen.getAllByRole('status');
    expect(statuses).toHaveLength(1);
    expect(statuses[0].hasAttribute('aria-busy')).toBe(false);
    const skeleton = screen.getByRole('main').querySelector(':scope > [aria-hidden="true"]');
    expect(skeleton).not.toBeNull();
    expect(skeleton?.querySelector('a, button, input, select, textarea, [tabindex]')).toBeNull();

    await act(async () => resolve(ticketPageFixture()));

    expect(skeleton?.isConnected).toBe(false);
    expect(statuses[0].isConnected).toBe(false);
    expect(screen.getAllByRole('textbox').length).toBeGreaterThan(0);
    router.dispose();
  });

  describe('취소', () => {
    async function openTicket(ticket: ticketsApi.MyTicket) {
      const fetchMyTicket = vi.spyOn(ticketsApi, 'fetchMyTicket').mockResolvedValue(ticket);
      renderMyTicket();
      await fillForm();
      fireEvent.click(submitButton());
      return fetchMyTicket;
    }

    it('입금 완료 티켓을 취소하면 같은 번호·비밀번호로 취소하고 환불 문의 연락처를 보여 준다', async () => {
      const cancelMyTicket = vi.spyOn(ticketsApi, 'cancelMyTicket').mockResolvedValue(
        myTicketFixture({
          status: 'CANCELED',
          tickets: [],
          cancelAction: 'NONE',
          canceledAt: '2026-10-05T14:20:00',
          refund: 'IN_PROGRESS',
        }),
      );
      await openTicket(myTicketFixture());

      fireEvent.click(await screen.findByRole('button', { name: '취소/환불하기' }));
      expect(screen.getByRole('dialog', { name: '정말 취소하시겠습니까?' })).toBeTruthy();
      fireEvent.click(screen.getByRole('button', { name: '취소' }));

      expect(await screen.findByRole('dialog', { name: '티켓이 취소되었어요' })).toBeTruthy();
      expect(cancelMyTicket).toHaveBeenCalledWith('8Kq2Zp', {
        phone: '010-1234-5678',
        password: '1234',
      });
      expect(screen.getAllByRole('region', { name: '주최 측 연락처' }).length).toBeGreaterThan(0);

      fireEvent.click(screen.getByRole('button', { name: '확인' }));
      expect(screen.getByText('취소된 티켓이에요')).toBeTruthy();
      expect(screen.getByText('환불 처리중')).toBeTruthy();
      expect(screen.getByText('10.05 14:20 취소')).toBeTruthy();
      expect(screen.queryByRole('button', { name: '취소/환불하기' })).toBeNull();
    });

    it('입금 대기 취소는 환불할 금액이 없다고 알린다', async () => {
      vi.spyOn(ticketsApi, 'cancelMyTicket').mockResolvedValue(
        myTicketFixture({ status: 'CANCELED', tickets: [], cancelAction: 'NONE', refund: null }),
      );
      await openTicket(
        myTicketFixture({ status: 'PAYMENT_PENDING', tickets: [], cancelAction: 'CANCEL' }),
      );

      fireEvent.click(await screen.findByRole('button', { name: '취소하기' }));
      fireEvent.click(screen.getByRole('button', { name: '취소' }));

      expect(await screen.findByRole('dialog', { name: '신청이 취소되었어요' })).toBeTruthy();
      expect(screen.getByText('환불할 금액이 없어요.')).toBeTruthy();
    });

    it('확인 팝업에서 아니요를 누르면 취소하지 않는다', async () => {
      const cancelMyTicket = vi.spyOn(ticketsApi, 'cancelMyTicket');
      await openTicket(myTicketFixture());

      fireEvent.click(await screen.findByRole('button', { name: '취소/환불하기' }));
      fireEvent.click(screen.getByRole('button', { name: '아니요' }));

      expect(screen.queryByRole('dialog')).toBeNull();
      expect(cancelMyTicket).not.toHaveBeenCalled();
    });

    it('취소 마감이 지나면 버튼을 끄고 주최 측 연락처를 보여 준다', async () => {
      await openTicket(myTicketFixture({ cancelDeadlinePassed: true }));

      const button = (await screen.findByRole('button', {
        name: '취소/환불하기',
      })) as HTMLButtonElement;
      expect(button.disabled).toBe(true);
      expect(screen.getByText(/10\.10 23:59/)).toBeTruthy();
      expect(screen.getByRole('region', { name: '주최 측 연락처' })).toBeTruthy();
    });

    it('입장한 티켓이 있으면 취소할 수 없다고 보여 준다', async () => {
      await openTicket(
        myTicketFixture({
          tickets: [
            { qrToken: 'qr-token-1', entered: true, enteredAt: '2026-10-12T18:42:00' },
            { qrToken: 'qr-token-2', entered: false, enteredAt: null },
          ],
          enteredCount: 1,
          cancelAction: 'NONE',
        }),
      );

      const button = (await screen.findByRole('button', {
        name: '입장한 티켓이 있어 취소할 수 없어요',
      })) as HTMLButtonElement;
      expect(button.disabled).toBe(true);
    });

    it('다른 기기에서 먼저 바뀌어 취소할 수 없으면 같은 취소를 다시 보내지 않고 티켓을 다시 읽는다', async () => {
      const cancelMyTicket = vi
        .spyOn(ticketsApi, 'cancelMyTicket')
        .mockRejectedValue(new HttpError(409, { code: 'BOOKING_008' }));
      const fetchMyTicket = await openTicket(myTicketFixture());
      await screen.findByText('티켓 1 / 2');
      fetchMyTicket.mockClear();
      fetchMyTicket.mockResolvedValue(
        myTicketFixture({ status: 'ENTERED', enteredCount: 2, cancelAction: 'NONE' }),
      );

      fireEvent.click(await screen.findByRole('button', { name: '취소/환불하기' }));
      fireEvent.click(screen.getByRole('button', { name: '취소' }));
      expect(await screen.findByRole('dialog', { name: '취소할 수 없어요' })).toBeTruthy();
      fireEvent.click(screen.getByRole('button', { name: '확인' }));

      expect(await screen.findByText('입장 완료')).toBeTruthy();
      expect(cancelMyTicket).toHaveBeenCalledTimes(1);
      expect(fetchMyTicket).toHaveBeenCalledTimes(1);
    });

    it('환불이 끝난 신청은 환불 내역과 문의처를 보여 준다', async () => {
      await openTicket(
        myTicketFixture({
          status: 'CANCELED',
          tickets: [],
          cancelAction: 'NONE',
          canceledAt: '2026-10-05T14:20:00',
          refund: 'DONE',
        }),
      );

      expect(await screen.findByText('환불이 완료됐어요')).toBeTruthy();
      expect(screen.getByText('30,000원 (2매)')).toBeTruthy();
      expect(screen.getByText('10.05 14:20')).toBeTruthy();
      expect(screen.getByRole('region', { name: '주최 측 연락처' })).toBeTruthy();
    });
  });
});
