export const routes = {
  home: '/',
  notices: '/notices',
  bandInvite: '/invite/:code',
  invalidBandInvite: '/invite/*',
  appOrigin: 'highfive://app',
  appStore: 'https://apps.apple.com/kr/app/id6827804884',
  googlePlay: 'https://play.google.com/store/apps/details?id=com.ject.highfive',
  /** 관객 공연 페이지 (신청 링크). 링크를 만들 때는 `generatePath(routes.ticketPage, { slug })` */
  ticketPage: '/t/:slug',
  /** 신청 3단계. 단계는 `?step=1|2|3` */
  ticketApply: '/t/:slug/apply',
  ticketComplete: '/t/:slug/complete',
  /** 내 티켓 조회 (#38) */
  myTicket: '/t/:slug/my',
  notFound: '*',
} as const;
