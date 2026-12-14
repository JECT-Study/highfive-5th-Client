import type { BookingResult, MyTicket, TicketPage } from './ticketsApi';

// 테스트용 응답. 값은 Figma 관객웹-공연페이지(2222:138765) 예시를 따른다.

export function ticketPageFixture(overrides: Partial<TicketPage> = {}): TicketPage {
  return {
    slug: '8Kq2Zp',
    status: 'SELLING',
    price: 15000,
    free: false,
    remainingCount: 5,
    cancelDeadline: '2026-10-10T23:59:00',
    intro: '홍대 놀이터에서 세 팀이 함께하는 락 공연이에요.',
    notice: '1. 공연은 전석 스탠딩으로 진행됩니다.',
    contact: { phone: '010-1234-5678', link: 'https://open.kakao.com/o/soeum' },
    concert: {
      title: '소음공장 합동공연',
      genres: ['락', '인디'],
      performDate: '2026-10-12',
      startTime: '19:00:00',
      endTime: '21:00:00',
      region: '서울 마포구',
      place: '홍대 놀이터',
      address: '서울 마포구 와우산로 00 지하 1층',
      posterImageUrl: null,
      teams: [
        {
          bandId: 1,
          bandName: '소음공장',
          lineupOrder: 1,
          setlist: [
            { trackId: 't1', songTitle: '세계의 노래', artist: null },
            { trackId: 't2', songTitle: "Don't Look Back in Anger", artist: 'Oasis' },
          ],
        },
        { bandId: 2, bandName: '새벽세시', lineupOrder: 2, setlist: [] },
        {
          bandId: 3,
          bandName: '오프비트',
          lineupOrder: 3,
          setlist: [{ trackId: 't3', songTitle: '청춘', artist: '김창완' }],
        },
      ],
    },
    invitedBands: [
      { bandId: 1, name: '소음공장' },
      { bandId: 2, name: '새벽세시' },
      { bandId: 3, name: '오프비트' },
    ],
    ...overrides,
  };
}

export function bookingResultFixture(overrides: Partial<BookingResult> = {}): BookingResult {
  return {
    bookingId: 10,
    status: 'PAYMENT_PENDING',
    payType: 'ONLINE',
    free: false,
    amount: 30000,
    depositorName: '김민수',
    account: { bankName: '국민은행', accountNumber: '123456-78-901234', accountHolder: '조하은' },
    summary: {
      concertTitle: '소음공장 합동공연',
      quantity: 2,
      invitedBandName: '오프비트',
      name: '김민수',
      phone: '01012345678',
    },
    ...overrides,
  };
}

/** 기본값은 입금 완료 2매, 아무도 입장 전 (Figma 내티켓재조회_입금완료_QR 2222:138914) */
export function myTicketFixture(overrides: Partial<MyTicket> = {}): MyTicket {
  return {
    bookingId: 10,
    status: 'PAID',
    payType: 'ONLINE',
    free: false,
    quantity: 2,
    amount: 30000,
    depositorName: '김민수',
    account: null,
    concert: {
      title: '소음공장 합동공연',
      performDate: '2026-10-12',
      startTime: '19:00:00',
      place: '홍대 놀이터',
    },
    tickets: [
      { qrToken: 'qr-token-1', entered: false, enteredAt: null },
      { qrToken: 'qr-token-2', entered: false, enteredAt: null },
    ],
    enteredCount: 0,
    cancelDeadline: '2026-10-10T23:59:00',
    cancelAction: 'REFUND',
    cancelDeadlinePassed: false,
    canceledAt: null,
    refund: null,
    contact: { phone: '010-1234-5678', link: 'https://open.kakao.com/o/soeum' },
    ...overrides,
  };
}
