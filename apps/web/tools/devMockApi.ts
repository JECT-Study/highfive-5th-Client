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

const pathPattern = /^\/api\/v1\/public\/ticket-pages\/(dev-mock(?:-[a-z]+)?)(\/bookings)?$/;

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

function send(res: ServerResponse, status: number, body: unknown) {
  res.statusCode = status;
  res.setHeader('Content-Type', 'application/json');
  res.end(JSON.stringify(body));
}

async function readJson(req: IncomingMessage): Promise<BookingBody> {
  const chunks: Buffer[] = [];
  for await (const chunk of req) chunks.push(chunk as Buffer);
  return JSON.parse(Buffer.concat(chunks).toString('utf8')) as BookingBody;
}

export function devMockApi(): Plugin {
  return {
    name: 'highfive-dev-mock-api',
    apply: 'serve',
    configureServer(server) {
      server.middlewares.use((req, res, next) => {
        const match = pathPattern.exec(req.url ?? '');
        if (!match) return next();
        const [, slug, bookings] = match;
        if (!bookings && req.method === 'GET') {
          send(res, 200, { status: 200, code: 'COMMON_000', data: ticketPage(slug) });
          return;
        }
        if (bookings && req.method === 'POST') {
          readJson(req).then(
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
