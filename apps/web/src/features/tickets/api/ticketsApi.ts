import { http } from '../../../shared/api/http';

// 관객 티켓 신청 (dev Swagger 태그 `관객 티켓 신청`, 2026-12-08). 로그인 없이 신청 링크의 slug로 부른다.

/** SELLING이 아니면 신청 버튼을 끈다. 공연 시작이 지나면 서버가 CLOSED로 준다 */
export type TicketPageStatus = 'SELLING' | 'PAUSED' | 'CLOSED';
/** 입금 시점. ONLINE = 지금(계좌이체), ONSITE = 공연 당일 현장에서 */
export type PayType = 'ONLINE' | 'ONSITE';
export type BookingStatus = 'PAYMENT_PENDING' | 'PAID' | 'ONSITE' | 'ENTERED' | 'CANCELED';

export type Song = {
  trackId: string;
  songTitle: string;
  /** 자작곡은 비어 있을 수 있다 */
  artist: string | null;
};

export type LineupTeam = {
  bandId: number;
  bandName: string;
  lineupOrder: number;
  setlist: Song[];
};

export type TicketPage = {
  slug: string;
  status: TicketPageStatus;
  /** 1장 가격. null이면 무료 */
  price: number | null;
  free: boolean;
  /** 고를 수 있는 최대 수량 */
  remainingCount: number;
  /** `2026-10-10T23:59:00` (시간대 없음) */
  cancelDeadline: string;
  intro: string | null;
  notice: string | null;
  contact: { phone: string | null; link: string | null };
  concert: {
    title: string;
    genres: string[];
    /** `2026-10-12` */
    performDate: string;
    /** `19:00:00` */
    startTime: string;
    endTime: string | null;
    region: string | null;
    place: string | null;
    address: string | null;
    posterImageUrl: string | null;
    teams: LineupTeam[];
  };
  /** 초대 밴드 선택지. 출연 순서대로 */
  invitedBands: { bandId: number; name: string }[];
};

export type BookingRequest = {
  quantity: number;
  name: string;
  /** 하이픈은 있어도 없어도 된다 */
  phone: string;
  /** 무료 공연은 서버가 무시한다 */
  payType: PayType;
  depositorName: string;
  /** null = 선택 안함 */
  invitedBandId: number | null;
  /** 숫자 4자리. 서버가 해시로만 저장한다 */
  password: string;
  passwordConfirm: string;
  /** 필수 동의 3개(수집·이용, 제3자 제공, 만 18세)를 모두 체크했을 때만 true로 보낸다 */
  privacyAgreed: boolean;
};

export type BookingResult = {
  bookingId: number;
  /** PAYMENT_PENDING(온라인 유료), ONSITE(현장), PAID(무료) */
  status: BookingStatus;
  payType: PayType;
  free: boolean;
  /** 가격 x 수량. 무료는 0 */
  amount: number;
  depositorName: string;
  /** 입금 대기일 때만 있다 */
  account: { bankName: string; accountNumber: string; accountHolder: string } | null;
  summary: {
    concertTitle: string;
    quantity: number;
    invitedBandName: string | null;
    name: string;
    /** 숫자만 `01012345678` */
    phone: string;
  };
};

/** 내 티켓 조회 본문. 비밀번호가 URL에 남지 않게 POST로 보낸다 */
export type MyTicketRequest = {
  /** 하이픈은 있어도 없어도 된다 */
  phone: string;
  /** 숫자 4자리 */
  password: string;
};

/** QR 1개 = 1명 입장. 화면에는 `qrToken`을 그대로 QR로 그린다 (앱 입장 스캐너가 읽는 값) */
export type TicketQr = {
  qrToken: string;
  /** true면 흐리게 보여 준다 */
  entered: boolean;
  /** `2026-10-12T18:42:00` (시간대 없음) */
  enteredAt: string | null;
};

/** 진행 중인 신청, 없으면 가장 최근에 취소한 신청 */
export type MyTicket = {
  bookingId: number;
  status: BookingStatus;
  payType: PayType;
  free: boolean;
  quantity: number;
  /** 가격 x 수량. 무료는 0 */
  amount: number;
  depositorName: string;
  /** 입금 대기일 때만 있다 */
  account: { bankName: string; accountNumber: string; accountHolder: string } | null;
  concert: { title: string; performDate: string; startTime: string; place: string };
  /** 1매당 1개. 입금 완료·현장·입장만 있고 입금 대기·취소는 빈 목록 */
  tickets: TicketQr[];
  enteredCount: number;
  /** `2026-10-10T23:59:00` (시간대 없음) */
  cancelDeadline: string;
  /** 취소 버튼 종류. 취소는 이 화면에서 아직 다루지 않는다 */
  cancelAction: 'REFUND' | 'CANCEL' | 'NONE';
  cancelDeadlinePassed: boolean;
  canceledAt: string | null;
  refund: 'IN_PROGRESS' | 'DONE' | null;
  contact: { phone: string | null; link: string | null };
};

type ApiResponse<T> = { data: T };

const ticketPagePath = (slug: string) => `/api/v1/public/ticket-pages/${encodeURIComponent(slug)}`;

/** 오류: TICKET_001(없는 링크이거나 다시 만들기 전의 링크) */
export async function fetchTicketPage(slug: string): Promise<TicketPage> {
  const res = await http.get<ApiResponse<TicketPage>>(ticketPagePath(slug));
  return res.data;
}

/**
 * 오류: COMMON_004(필수값·형식·동의), BOOKING_004(비밀번호 확인 불일치), TICKET_001(페이지 없음),
 * BOOKING_001(일시중지·마감), BOOKING_005(출연 밴드가 아님), BOOKING_003(같은 번호로 이미 신청),
 * BOOKING_002(남은 수량 초과)
 */
export async function createBooking(slug: string, body: BookingRequest): Promise<BookingResult> {
  const res = await http.post<ApiResponse<BookingResult>>(`${ticketPagePath(slug)}/bookings`, body);
  return res.data;
}

/**
 * 오류: COMMON_004(형식), TICKET_001(페이지 없음), BOOKING_006(예매 기록 없음),
 * BOOKING_007(번호 또는 비밀번호 불일치), BOOKING_022(5번 틀려 30분 잠금)
 */
export async function fetchMyTicket(slug: string, body: MyTicketRequest): Promise<MyTicket> {
  const res = await http.post<ApiResponse<MyTicket>>(`${ticketPagePath(slug)}/my-ticket`, body);
  return res.data;
}

/**
 * 신청 전체를 취소하고 바뀐 티켓을 돌려준다. 입금 대기는 환불 없이, 입금 완료는 `refund: IN_PROGRESS`로 바뀐다.
 * 오류: TICKET_001, BOOKING_006, BOOKING_007, BOOKING_022,
 * BOOKING_008(입장했거나 이미 취소함), BOOKING_009(취소 마감 지남)
 */
export async function cancelMyTicket(slug: string, body: MyTicketRequest): Promise<MyTicket> {
  const res = await http.post<ApiResponse<MyTicket>>(
    `${ticketPagePath(slug)}/my-ticket/cancel`,
    body,
  );
  return res.data;
}

// 비밀번호 찾기 (spec 39): 문자 인증번호 → 확인 → 새 비밀번호. 로그인 없이 신청 링크의 slug로 부른다.

/**
 * 신청한 번호로 6자리 인증번호를 보낸다. 3분 동안 유효하고, 다시 받으면 이전 번호는 못 쓴다.
 * 오류: COMMON_004(번호 형식), TICKET_001, BOOKING_014(이 번호로 신청한 내역 없음), BOOKING_017(3번 틀려 잠김),
 * BOOKING_020(1분 안 재요청), BOOKING_021(하루 5번 초과), BOOKING_019(문자 발송 실패)
 */
export async function requestResetCode(slug: string, phone: string): Promise<void> {
  await http.post<ApiResponse<{ expiresAt: string }>>(
    `${ticketPagePath(slug)}/password-reset/code`,
    { phone },
  );
}

/**
 * 인증번호가 맞으면 새 비밀번호 설정에 쓸 `resetToken`(10분 안에 한 번)을 준다. 3번 틀리면 5분 잠긴다.
 * 오류: COMMON_004, TICKET_001, BOOKING_015(만료), BOOKING_016(불일치), BOOKING_017(잠김)
 */
export async function verifyResetCode(slug: string, phone: string, code: string): Promise<string> {
  const res = await http.post<ApiResponse<{ resetToken: string }>>(
    `${ticketPagePath(slug)}/password-reset/verify`,
    { phone, code },
  );
  return res.data.resetToken;
}

/**
 * 새 비밀번호를 정한다. 바꾸면 이전 비밀번호로는 조회할 수 없다.
 * 오류: COMMON_004(4자리 숫자가 아님), BOOKING_004(확인 불일치), TICKET_001, BOOKING_018(인증 만료·이미 사용)
 */
export async function resetPassword(
  slug: string,
  body: { resetToken: string; password: string; passwordConfirm: string },
): Promise<void> {
  await http.put<ApiResponse<unknown>>(`${ticketPagePath(slug)}/password-reset/password`, body);
}
