import type { TicketPage } from './api/ticketsApi';

// 신청 2단계 필수 동의 문구 (spec 35 비고, Figma 2614:35295).
// 수집·이용 동의 전문은 Notion 페이지(audienceLinks.ts)를 연다. 제3자 제공 전문은 받은 문서가 없어
// spec의 요약으로 만든 초안이다. 확정 문구를 받으면 여기만 바꾼다.

export type ConsentKind = 'privacy' | 'thirdParty';

export type ConsentDocument = {
  title: string;
  items: { label: string; value: string }[];
  note: string;
};

/** 체크박스 아래 요약 */
export const consentSummary: Record<ConsentKind, string[]> = {
  privacy: [
    '수집 항목: 이름, 휴대폰 번호, 입금자명, 비밀번호',
    '이용 목적: 신청 확인, 입금 확인, 입장 확인',
    '보유 기간: 공연 종료 후 6개월',
  ],
  thirdParty: ['제공받는 자: 이 공연 참여 밴드', '제공 항목: 이름, 휴대폰 번호, 입금자명'],
};

const refusalNote = '동의하지 않을 수 있으나, 동의하지 않으면 티켓을 신청할 수 없어요.';

/** 제3자 제공 "보기" 전문. 공연명과 참여 밴드를 공연 정보에서 채운다 */
export function thirdPartyDocument(page: TicketPage): ConsentDocument {
  const bands = [...page.concert.teams]
    .sort((a, b) => a.lineupOrder - b.lineupOrder)
    .map((team) => team.bandName)
    .join(', ');
  return {
    title: '개인정보 제3자 제공 동의',
    items: [
      { label: '공연', value: page.concert.title },
      // 응답에 주최 밴드 구분이 없어 참여 밴드 전체를 적는다
      { label: '제공받는 자', value: `이 공연 참여 밴드 (${bands})` },
      { label: '제공 항목', value: '이름, 휴대폰 번호, 입금자명' },
      { label: '제공 목적', value: '입금 확인, 공연 당일 입장 확인' },
      { label: '보유 기간', value: '공연 종료 후 6개월' },
    ],
    note: refusalNote,
  };
}
