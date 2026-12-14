import { afterEach, describe, expect, it, vi } from 'vitest';
import { HttpError } from '../../../shared/api/http';
import { createBooking, fetchMyTicket, fetchTicketPage, type BookingRequest } from './ticketsApi';
import { bookingResultFixture, myTicketFixture, ticketPageFixture } from './ticketsFixtures';

function respond(status: number, body: unknown) {
  const fetchMock = vi.fn().mockResolvedValue(new Response(JSON.stringify(body), { status }));
  vi.stubGlobal('fetch', fetchMock);
  return fetchMock;
}

afterEach(() => {
  vi.unstubAllGlobals();
});

const request: BookingRequest = {
  quantity: 2,
  name: '김민수',
  phone: '010-1234-5678',
  payType: 'ONLINE',
  depositorName: '김민수',
  invitedBandId: 3,
  password: '1234',
  passwordConfirm: '1234',
  privacyAgreed: true,
};

describe('ticketsApi', () => {
  it('공연 페이지 응답의 data를 돌려준다', async () => {
    const page = ticketPageFixture();
    const fetchMock = respond(200, { status: 200, code: 'COMMON_000', data: page });

    await expect(fetchTicketPage('8Kq2Zp')).resolves.toEqual(page);
    expect(fetchMock.mock.calls[0][0]).toBe('/api/v1/public/ticket-pages/8Kq2Zp');
  });

  it('신청 본문을 POST로 보내고 결과의 data를 돌려준다', async () => {
    const result = bookingResultFixture();
    const fetchMock = respond(201, { status: 201, data: result });

    await expect(createBooking('8Kq2Zp', request)).resolves.toEqual(result);
    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toBe('/api/v1/public/ticket-pages/8Kq2Zp/bookings');
    expect(init.method).toBe('POST');
    expect(JSON.parse(init.body)).toEqual(request);
  });

  it('내 티켓은 번호·비밀번호를 URL이 아닌 POST 본문으로 보낸다', async () => {
    const ticket = myTicketFixture();
    const fetchMock = respond(200, { status: 200, code: 'COMMON_000', data: ticket });

    await expect(
      fetchMyTicket('8Kq2Zp', { phone: '010-1234-5678', password: '1234' }),
    ).resolves.toEqual(ticket);
    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toBe('/api/v1/public/ticket-pages/8Kq2Zp/my-ticket');
    expect(url).not.toContain('1234');
    expect(init.method).toBe('POST');
    expect(JSON.parse(init.body)).toEqual({ phone: '010-1234-5678', password: '1234' });
  });

  it('서버 오류는 code를 가진 HttpError로 던진다', async () => {
    respond(409, { status: 409, code: 'BOOKING_003', message: '이미 신청' });

    const error = await createBooking('8Kq2Zp', request).catch((e: unknown) => e);
    expect(error).toBeInstanceOf(HttpError);
    expect((error as HttpError).code).toBe('BOOKING_003');
  });
});
