import type { IncomingMessage, ServerResponse } from 'node:http';
import type { Plugin } from 'vite';

// `pnpm dev`에서만 켜지는 관객 티켓 API 목업. 빌드 결과에는 들어가지 않는다 (apply: 'serve').
// 실제 신청 링크가 없어도 /t/dev-mock 으로 공연 페이지 → 신청 → 완료를 끝까지 볼 수 있다.
//   /t/dev-mock          판매 중 (유료)
//   /t/dev-mock-free     무료
//   /t/dev-mock-paused   일시중지
//   /t/dev-mock-closed   마감
//   /t/dev-mock-soldout  남은 수량 0
// 신청할 때 연락처를 010-0000-0000 으로 쓰면 "이미 신청한 번호"(BOOKING_003) 오류를 돌려준다.
// 내 티켓 조회(/t/dev-mock/my)는 비밀번호로 상태를 고른다. 번호가 010-0000-0000이면 예매 기록 없음.
//   1111 입금 대기 · 2222 입금 완료 · 3333 1명 입장 · 4444 모두 입장 · 5555 현장 결제
//   6666 입금 완료·취소 마감 지남 · 7777 취소·환불 처리 중 · 8888 취소·환불 완료
//   0000 번호·비밀번호 불일치(BOOKING_007) · 9999 5번 틀려 잠김(BOOKING_022)
// 취소(/my-ticket/cancel)는 저장하지 않고 고른 상태를 취소한 결과만 돌려준다. 다시 조회하면 처음 상태로 보인다.
// 비밀번호 찾기: 번호 010-0000-0000은 신청 내역 없음, 010-9999-9999는 3번 틀려 잠김.
//   인증번호는 아무 6자리나 맞다. 000000은 불일치, 999999는 3번 틀려 잠김. 새 비밀번호는 저장하지 않는다.

const pathPattern =
  /^\/api\/v1\/public\/ticket-pages\/(dev-mock(?:-[a-z]+)?)(\/bookings|\/my-ticket(?:\/cancel)?|\/password-reset\/(?:code|verify|password))?$/;

function ticketPage(slug: string) {
  const variant = slug.replace(/^dev-mock-?/, '');
  const free = variant === 'free';
  return {
    slug,
    status: variant === 'paused' ? 'PAUSED' : variant === 'closed' ? 'CLOSED' : 'SELLING',
    price: free ? null : 15000,
    free,
    remainingCount: variant === 'soldout' ? 0 : 5,
    cancelDeadline: '2026-10-10T23:59:00',
    intro:
      '홍대 놀이터에서 세 팀이 함께하는 락 공연이에요.\n각 팀의 자작곡과 커버곡을 함께 들려드려요.',
    notice:
      '1. 공연은 전석 스탠딩으로 진행됩니다.\n2. 주차공간이 따로 없어 대중교통 이용을 권장드립니다.\n3. 내부 음료 반입이 불가합니다.',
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
            { trackId: 't3', songTitle: '청춘', artist: '김창완' },
            { trackId: 't4', songTitle: '나는 나비', artist: 'YB' },
          ],
        },
        { bandId: 2, bandName: '새벽세시', lineupOrder: 2, setlist: [] },
        {
          bandId: 3,
          bandName: '오프비트',
          lineupOrder: 3,
          setlist: [{ trackId: 't5', songTitle: 'Creep', artist: 'Radiohead' }],
        },
      ],
    },
    invitedBands: [
      { bandId: 1, name: '소음공장' },
      { bandId: 2, name: '새벽세시' },
      { bandId: 3, name: '오프비트' },
    ],
  };
}

type BookingBody = {
  quantity: number;
  name: string;
  phone: string;
  payType: 'ONLINE' | 'ONSITE';
  depositorName: string;
  invitedBandId: number | null;
};

function bookingResult(slug: string, body: BookingBody) {
  const page = ticketPage(slug);
  const onsite = body.payType === 'ONSITE';
  const band = page.invitedBands.find((item) => item.bandId === body.invitedBandId);
  return {
    bookingId: Date.now(),
    status: page.free ? 'PAID' : onsite ? 'ONSITE' : 'PAYMENT_PENDING',
    payType: body.payType,
    free: page.free,
    amount: (page.price ?? 0) * body.quantity,
    depositorName: body.depositorName,
    account:
      page.free || onsite
        ? null
        : { bankName: '국민은행', accountNumber: '123456-78-901234', accountHolder: '조하은' },
    summary: {
      concertTitle: page.concert.title,
      quantity: body.quantity,
      invitedBandName: band?.name ?? null,
      name: body.name,
      phone: body.phone.replace(/\D/g, ''),
    },
  };
}

type MyTicketBody = { phone: string; password: string };

const myTicketErrors: Record<string, { status: number; code: string }> = {
  '0000': { status: 401, code: 'BOOKING_007' },
  '9999': { status: 429, code: 'BOOKING_022' },
};

function baseTicket(slug: string, password: string) {
  const page = ticketPage(slug);
  const quantity = 2;
  const pending = password === '1111';
  const onsite = password === '5555';
  const entered = password === '4444' ? 2 : password === '3333' ? 1 : 0;
  return {
    bookingId: 10,
    status: pending
      ? 'PAYMENT_PENDING'
      : onsite
        ? 'ONSITE'
        : entered === quantity
          ? 'ENTERED'
          : 'PAID',
    payType: onsite ? 'ONSITE' : 'ONLINE',
    free: page.free,
    quantity,
    amount: (page.price ?? 0) * quantity,
    depositorName: '김민수',
    account: pending
      ? { bankName: '국민은행', accountNumber: '123456-78-901234', accountHolder: '조하은' }
      : null,
    concert: {
      title: page.concert.title,
      performDate: page.concert.performDate,
      startTime: page.concert.startTime,
      place: page.concert.place,
    },
    tickets: pending
      ? []
      : Array.from({ length: quantity }, (_, index) => ({
          qrToken: `dev-mock-qr-${index + 1}`,
          entered: index < entered,
          enteredAt: index < entered ? `2026-10-12T18:4${index + 2}:00` : null,
        })),
    enteredCount: entered,
    cancelDeadline: page.cancelDeadline,
    cancelAction: entered > 0 ? 'NONE' : pending || page.free ? 'CANCEL' : 'REFUND',
    cancelDeadlinePassed: password === '6666',
    canceledAt: null as string | null,
    refund: null as Refund,
    contact: page.contact,
  };
}

type Refund = 'IN_PROGRESS' | 'DONE' | null;

/** 취소 결과. 입금 완료(유료 온라인)만 환불이 필요하다 */
function canceled(ticket: ReturnType<typeof baseTicket>, refund?: Refund) {
  return {
    ...ticket,
    status: 'CANCELED',
    account: null,
    tickets: [],
    cancelAction: 'NONE',
    canceledAt: '2026-10-05T14:20:00',
    refund: refund ?? (ticket.status === 'PAID' && !ticket.free ? 'IN_PROGRESS' : null),
  };
}

/** 7777·8888은 이미 취소한 신청을 준다 (서버는 진행 중인 신청이 없으면 최근 취소 건을 준다) */
function myTicket(slug: string, password: string) {
  const refund: Refund = password === '7777' ? 'IN_PROGRESS' : password === '8888' ? 'DONE' : null;
  return refund ? canceled(baseTicket(slug, '2222'), refund) : baseTicket(slug, password);
}

type ResetBody = { phone?: string; code?: string; resetToken?: string };

function resetResponse(sub: string, body: ResetBody): { status: number; body: unknown } {
  const phone = body.phone?.replace(/\D/g, '');
  const error = (status: number, code: string) => ({ status, body: { status, code } });
  if (sub === '/password-reset/code') {
    if (phone === '01000000000') return error(404, 'BOOKING_014');
    if (phone === '01099999999') return error(429, 'BOOKING_017');
    return { status: 200, body: { status: 200, data: { expiresAt: '2026-10-05T14:23:00' } } };
  }
  if (sub === '/password-reset/verify') {
    if (body.code === '000000') return error(400, 'BOOKING_016');
    if (body.code === '999999') return error(429, 'BOOKING_017');
    return { status: 200, body: { status: 200, data: { resetToken: 'dev-mock-reset-token' } } };
  }
  return { status: 200, body: { status: 200, data: {} } };
}

function send(res: ServerResponse, status: number, body: unknown) {
  res.statusCode = status;
  res.setHeader('Content-Type', 'application/json');
  res.end(JSON.stringify(body));
}

async function readJson<T>(req: IncomingMessage): Promise<T> {
  const chunks: Buffer[] = [];
  for await (const chunk of req) chunks.push(chunk as Buffer);
  return JSON.parse(Buffer.concat(chunks).toString('utf8')) as T;
}

export function devMockApi(): Plugin {
  return {
    name: 'highfive-dev-mock-api',
    apply: 'serve',
    configureServer(server) {
      server.middlewares.use((req, res, next) => {
        const match = pathPattern.exec(req.url ?? '');
        if (!match) return next();
        const [, slug, sub] = match;
        if (
          sub?.startsWith('/password-reset/') &&
          (req.method === 'POST' || req.method === 'PUT')
        ) {
          readJson<ResetBody>(req).then(
            (body) => {
              const result = resetResponse(sub, body);
              setTimeout(() => send(res, result.status, result.body), 400);
            },
            () => send(res, 400, { status: 400, code: 'COMMON_004' }),
          );
          return;
        }
        if (sub?.startsWith('/my-ticket') && req.method === 'POST') {
          const cancel = sub === '/my-ticket/cancel';
          readJson<MyTicketBody>(req).then(
            (body) => {
              const error = myTicketErrors[body.password];
              const ticket = myTicket(slug, body.password);
              setTimeout(() => {
                if (body.phone.replace(/\D/g, '') === '01000000000') {
                  send(res, 404, { status: 404, code: 'BOOKING_006', message: '예매 기록 없음' });
                } else if (error) {
                  send(res, error.status, { status: error.status, code: error.code });
                } else if (cancel && (ticket.enteredCount > 0 || ticket.status === 'CANCELED')) {
                  send(res, 409, { status: 409, code: 'BOOKING_008' });
                } else if (cancel && ticket.cancelDeadlinePassed) {
                  send(res, 409, { status: 409, code: 'BOOKING_009' });
                } else {
                  send(res, 200, {
                    status: 200,
                    data: cancel && ticket.status !== 'CANCELED' ? canceled(ticket) : ticket,
                  });
                }
              }, 400);
            },
            () => send(res, 400, { status: 400, code: 'COMMON_004' }),
          );
          return;
        }
        const bookings = sub === '/bookings';
        if (!sub && req.method === 'GET') {
          send(res, 200, { status: 200, code: 'COMMON_000', data: ticketPage(slug) });
          return;
        }
        if (bookings && req.method === 'POST') {
          readJson<BookingBody>(req).then(
            (body) => {
              if (body.phone.replace(/\D/g, '') === '01000000000') {
                send(res, 409, { status: 409, code: 'BOOKING_003', message: '이미 신청한 번호' });
                return;
              }
              // 요청 중 화면(점 3개)을 볼 수 있게 조금 늦게 답한다
              setTimeout(
                () => send(res, 201, { status: 201, data: bookingResult(slug, body) }),
                600,
              );
            },
            () => send(res, 400, { status: 400, code: 'COMMON_004' }),
          );
          return;
        }
        next();
      });
    },
  };
}
