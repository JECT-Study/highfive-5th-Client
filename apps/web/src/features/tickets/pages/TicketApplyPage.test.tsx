import { act, cleanup, fireEvent, render, screen, within } from '@testing-library/react';
import { createMemoryRouter, RouterProvider, useLocation } from 'react-router';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { routes } from '../../../app/routes';
import { HttpError } from '../../../shared/api/http';
import * as ticketsApi from '../api/ticketsApi';
import { bookingResultFixture, ticketPageFixture } from '../api/ticketsFixtures';
import { readCompletion } from '../applyCompletion';
import { privacyConsentUrl } from '../audienceLinks';
import { TicketApplyPage } from './TicketApplyPage';

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

function CompleteProbe() {
  const completion = readCompletion(useLocation().state);
  return <p>complete {completion?.result.bookingId}</p>;
}

function renderApply(
  entry = '/t/8Kq2Zp/apply',
  page: ticketsApi.TicketPage | Promise<ticketsApi.TicketPage> = ticketPageFixture(),
) {
  vi.spyOn(ticketsApi, 'fetchTicketPage').mockReturnValue(Promise.resolve(page));
  const router = createMemoryRouter(
    [
      { path: routes.ticketPage, element: <p>concert</p> },
      { path: routes.ticketApply, element: <TicketApplyPage /> },
      { path: routes.ticketComplete, element: <CompleteProbe /> },
    ],
    { initialEntries: ['/t/8Kq2Zp', entry], initialIndex: 1 },
  );
  render(<RouterProvider router={router} />);
  return router;
}

const nextButton = () => screen.getByRole('button', { name: '다음' }) as HTMLButtonElement;
const step = (router: ReturnType<typeof renderApply>) =>
  new URLSearchParams(router.state.location.search).get('step');

async function fillInfoStep() {
  fireEvent.change(await screen.findByLabelText('이름'), { target: { value: '김민수' } });
  fireEvent.change(screen.getByLabelText('연락처'), { target: { value: '01012345678' } });
  fireEvent.click(screen.getByRole('button', { name: '공연 당일 현장에서' }));
  fireEvent.click(screen.getByRole('button', { name: '수량 늘리기' }));
}

function agreeAll() {
  fireEvent.click(screen.getByRole('checkbox', { name: '전체 동의' }));
}

function typePin(pin: string) {
  for (const digit of pin) fireEvent.click(screen.getByRole('button', { name: digit }));
}

async function reachPasswordStep(router: ReturnType<typeof renderApply>) {
  await fillInfoStep();
  fireEvent.click(nextButton());
  agreeAll();
  fireEvent.click(nextButton());
  expect(step(router)).toBe('3');
}

describe('TicketApplyPage', () => {
  it('1단계는 이름·연락처·입금 시점을 채워야 다음이 켜지고, 번호에 하이픈을 넣는다', async () => {
    const router = renderApply();

    fireEvent.change(await screen.findByLabelText('이름'), { target: { value: '김민수' } });
    expect(nextButton().disabled).toBe(true);
    fireEvent.change(screen.getByLabelText('연락처'), { target: { value: '01012345678' } });
    expect((screen.getByLabelText('연락처') as HTMLInputElement).value).toBe('010-1234-5678');
    expect(nextButton().disabled).toBe(true);
    fireEvent.click(screen.getByRole('button', { name: '지금' }));
    expect(nextButton().disabled).toBe(false);

    fireEvent.click(nextButton());
    expect(step(router)).toBe('2');
    router.dispose();
  });

  it('수량은 1 아래로, 남은 수량 위로 고를 수 없고 합계가 바뀐다', async () => {
    const router = renderApply('/t/8Kq2Zp/apply', ticketPageFixture({ remainingCount: 2 }));

    const minus = (await screen.findByRole('button', { name: '수량 줄이기' })) as HTMLButtonElement;
    const plus = screen.getByRole('button', { name: '수량 늘리기' }) as HTMLButtonElement;
    expect(minus.disabled).toBe(true);
    fireEvent.click(plus);
    expect(plus.disabled).toBe(true);
    expect(screen.getByText('30,000원')).toBeDefined();
    router.dispose();
  });

  it('휴대폰 번호 형식이 틀리면 입력칸을 떠날 때 오류로 표시한다', async () => {
    const router = renderApply();

    const phone = await screen.findByLabelText('연락처');
    fireEvent.change(phone, { target: { value: '0212345' } });
    fireEvent.blur(phone);
    expect(phone.getAttribute('aria-invalid')).toBe('true');
    router.dispose();
  });

  it('2단계는 전체 동의로 필수 3개를 한 번에 체크하고, 하나라도 빠지면 다음이 꺼진다', async () => {
    const router = renderApply();
    await fillInfoStep();
    fireEvent.click(nextButton());

    expect(nextButton().disabled).toBe(true);
    agreeAll();
    const checkboxes = screen.getAllByRole('checkbox') as HTMLInputElement[];
    expect(checkboxes.every((box) => box.checked)).toBe(true);
    expect(nextButton().disabled).toBe(false);

    fireEvent.click(screen.getByRole('checkbox', { name: '[필수] 만 18세 이상입니다' }));
    expect(nextButton().disabled).toBe(true);
    expect((screen.getByRole('checkbox', { name: '전체 동의' }) as HTMLInputElement).checked).toBe(
      false,
    );
    router.dispose();
  });

  it('"이름과 같아요"를 풀고 입금자명을 비우면 넘어갈 수 없다', async () => {
    const router = renderApply();
    await fillInfoStep();
    fireEvent.click(nextButton());
    agreeAll();

    fireEvent.click(screen.getByRole('checkbox', { name: '이름과 같아요' }));
    expect(nextButton().disabled).toBe(true);
    fireEvent.change(screen.getByLabelText('입금자명'), { target: { value: '김엄마' } });
    expect(nextButton().disabled).toBe(false);
    router.dispose();
  });

  it('제3자 제공 "보기"는 공연명과 참여 밴드를 채운 전문을 연다', async () => {
    const router = renderApply();
    await fillInfoStep();
    fireEvent.click(nextButton());

    fireEvent.click(screen.getByRole('button', { name: /제3자 제공 동의 전문 보기/ }));
    const sheet = screen.getByRole('dialog');
    expect(within(sheet).getByText('소음공장 합동공연')).toBeDefined();
    expect(within(sheet).getByText(/소음공장, 새벽세시, 오프비트/)).toBeDefined();
    fireEvent.click(within(sheet).getByRole('button', { name: '뒤로' }));
    expect(screen.queryByRole('dialog')).toBeNull();
    router.dispose();
  });

  it('수집·이용 동의 "보기"는 전문 웹 페이지를 새 창으로 연다', async () => {
    const router = renderApply();
    await fillInfoStep();
    fireEvent.click(nextButton());

    const link = screen.getByRole('link', { name: /수집 및 이용 동의 전문 보기/ });
    expect(link.getAttribute('href')).toBe(privacyConsentUrl);
    expect(link.getAttribute('target')).toBe('_blank');
    router.dispose();
  });

  it('입력 없이 뒤 단계 주소로 들어오면 1단계로 돌린다', async () => {
    const router = renderApply('/t/8Kq2Zp/apply?step=3');

    await screen.findByLabelText('이름');
    expect(step(router)).toBeNull();
    router.dispose();
  });

  it('비밀번호 확인이 다르면 빨간 안내 후 다시 받고, 같으면 신청해 완료 화면으로 간다', async () => {
    const create = vi
      .spyOn(ticketsApi, 'createBooking')
      .mockResolvedValue(bookingResultFixture({ bookingId: 77 }));
    const router = renderApply();
    await reachPasswordStep(router);

    typePin('1234');
    typePin('1235');
    expect(screen.getByRole('alert')).toBeDefined();
    expect(create).not.toHaveBeenCalled();

    typePin('1234');
    expect(await screen.findByText('complete 77')).toBeDefined();
    expect(create).toHaveBeenCalledTimes(1);
    expect(create).toHaveBeenCalledWith('8Kq2Zp', {
      quantity: 2,
      name: '김민수',
      phone: '010-1234-5678',
      payType: 'ONSITE',
      depositorName: '김민수',
      invitedBandId: null,
      password: '1234',
      passwordConfirm: '1234',
      privacyAgreed: true,
    });
    // 완료 화면에서 뒤로 가도 비밀번호 단계로 돌아가지 않는다 (replace)
    expect(router.state.historyAction).toBe('REPLACE');
    router.dispose();
  });

  it('신청 중에는 키패드를 막아 같은 신청을 두 번 보내지 않는다', async () => {
    let resolve: (value: ticketsApi.BookingResult) => void = () => {};
    const create = vi
      .spyOn(ticketsApi, 'createBooking')
      .mockReturnValue(new Promise((r) => (resolve = r)));
    const router = renderApply();
    await reachPasswordStep(router);

    typePin('1234');
    typePin('1234');
    expect((screen.getByRole('button', { name: '1' }) as HTMLButtonElement).disabled).toBe(true);
    typePin('1');
    expect(create).toHaveBeenCalledTimes(1);

    await act(async () => resolve(bookingResultFixture()));
    router.dispose();
  });

  it('남은 수량 초과(BOOKING_002)면 안내 후 1단계로 돌아가 수량을 다시 고른다', async () => {
    vi.spyOn(ticketsApi, 'createBooking').mockRejectedValue(
      new HttpError(409, { code: 'BOOKING_002' }),
    );
    const router = renderApply();
    await reachPasswordStep(router);

    typePin('12341234');
    const dialog = await screen.findByRole('dialog');
    fireEvent.click(within(dialog).getAllByRole('button').at(-1)!);
    expect(step(router)).toBeNull();
    expect(await screen.findByLabelText('이름')).toBeDefined();
    expect((screen.getByLabelText('이름') as HTMLInputElement).value).toBe('김민수');
    router.dispose();
  });

  it('응답을 받지 못하면 같은 비밀번호로 다시 시도할 수 있다', async () => {
    const create = vi
      .spyOn(ticketsApi, 'createBooking')
      .mockRejectedValueOnce(new TypeError('Failed to fetch'))
      .mockResolvedValueOnce(bookingResultFixture({ bookingId: 5 }));
    const router = renderApply();
    await reachPasswordStep(router);

    typePin('12341234');
    const dialog = await screen.findByRole('dialog');
    fireEvent.click(within(dialog).getAllByRole('button').at(-1)!);
    expect(await screen.findByText('complete 5')).toBeDefined();
    expect(create).toHaveBeenCalledTimes(2);
    expect(create.mock.calls[1][1].password).toBe('1234');
    router.dispose();
  });

  it('신청 중 화면을 떠나면 늦은 응답으로 완료 화면에 끌고 가지 않는다', async () => {
    let resolve: (value: ticketsApi.BookingResult) => void = () => {};
    vi.spyOn(ticketsApi, 'createBooking').mockReturnValue(new Promise((r) => (resolve = r)));
    const router = renderApply();
    await reachPasswordStep(router);

    typePin('12341234');
    await act(() => router.navigate('/t/8Kq2Zp'));
    await act(async () => resolve(bookingResultFixture()));
    expect(router.state.location.pathname).toBe('/t/8Kq2Zp');
    router.dispose();
  });

  it('판매 중이 아니면 신청 단계를 열지 않는다', async () => {
    const router = renderApply('/t/8Kq2Zp/apply', ticketPageFixture({ status: 'PAUSED' }));

    await screen.findByRole('heading', { level: 1 });
    expect(screen.queryByLabelText('이름')).toBeNull();
    router.dispose();
  });

  it('무료 공연은 입금 시점과 입금자명을 묻지 않는다', async () => {
    const create = vi
      .spyOn(ticketsApi, 'createBooking')
      .mockResolvedValue(
        bookingResultFixture({ status: 'PAID', free: true, amount: 0, account: null }),
      );
    const router = renderApply('/t/8Kq2Zp/apply', ticketPageFixture({ price: null, free: true }));

    fireEvent.change(await screen.findByLabelText('이름'), { target: { value: '김민수' } });
    fireEvent.change(screen.getByLabelText('연락처'), { target: { value: '01012345678' } });
    expect(screen.queryByRole('button', { name: '지금' })).toBeNull();
    fireEvent.click(nextButton());
    expect(screen.queryByLabelText('입금자명')).toBeNull();
    agreeAll();
    fireEvent.click(nextButton());
    typePin('12341234');

    await screen.findByText(/complete/);
    expect(create.mock.calls[0][1].depositorName).toBe('김민수');
    router.dispose();
  });

  it('공연 정보를 받기 전에는 busy 없는 안내 하나와 조작할 수 없는 폼 골격을 보이고, 받으면 골격을 치운다', async () => {
    let resolve!: (page: ticketsApi.TicketPage) => void;
    const router = renderApply(
      '/t/8Kq2Zp/apply',
      new Promise<ticketsApi.TicketPage>((done) => (resolve = done)),
    );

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
});
