# 관객 티켓 신청 (웹)

- dev 서버: `https://dev-api.highfive-app.link` (Swagger `/swagger-ui/index.html`, 태그 `관객 티켓 신청`). 2026-12-08 Swagger 기준. 로그인 없이 신청 링크의 `slug`로 부른다.
- 기능명세서 35·36 (JECT-197): 관객이 모바일 웹 링크로 들어와 공연 정보를 보고, 신청 정보를 입력하고, 숫자 4자리 비밀번호를 정해 신청한다.
- 주최 측 판매 관리(페이지 생성·일시중지·마감)는 [ticket-page.md](./ticket-page.md). 내 티켓 조회(#38)는 [audience-my-ticket.md](./audience-my-ticket.md).

## 웹 흐름 (Figma `와이어프레임 New/컴포넌트` 페이지)

| 주소 | 화면 | Figma |
| --- | --- | --- |
| `/t/:slug` | 공연 페이지. 판매 중·일시중지·마감·무료 | 2222:138765 · 2216:136149 · 2216:136333 · 2654:44838 |
| `/t/:slug/apply` | 1단계 정보 입력 (수량·이름·연락처·입금 시점) | 2216:136480 |
| `/t/:slug/apply?step=2` | 2단계 신청 정보 (입금자명·초대 밴드·필수 동의 3개) | 2614:35295 |
| `/t/:slug/apply?step=3` | 3단계 비밀번호 (입력 → 확인 → 불일치/일치) | 2216:136527 · 136578 · 136629 |
| `/t/:slug/complete` | 신청 완료. 온라인·현장·무료 | 2216:136680 · 2216:136720 |
| `/t/:slug/my` | 내 티켓 조회 (#38, [audience-my-ticket.md](./audience-my-ticket.md)) | 2222:138836 등 |

- 입력값은 신청 화면 메모리에만 둔다. URL에는 단계 번호만 들어가고, 새로고침으로 입력을 잃으면 1단계로 돌아간다.
- 완료 화면 값은 router location state로 넘긴다. 완료 화면은 신청 단계를 대체(replace)하므로 뒤로 가도 비밀번호 단계로 돌아가지 않는다.
- 비밀번호는 3단계 컴포넌트 상태에만 있고 신청 본문으로만 보낸다. 서버가 해시로 저장한다.

## 공연 페이지 `GET /api/v1/public/ticket-pages/{slug}`

| 필드 | 화면 |
| --- | --- |
| status (`SELLING`/`PAUSED`/`CLOSED`) | `접수 중`·`일시중지 중`·`마감됨` 태그, 안내, 신청 버튼. SELLING이 아니면 버튼을 끈다 |
| price · free | 티켓 가격, 신청 하단 합계. `price=null`이면 `무료`, 입금 시점·입금자명을 묻지 않는다 |
| remainingCount | 수량 최대값. 0이면 판매 중이어도 신청 버튼을 끈다 |
| cancelDeadline | 취소와 환불의 취소 마감일 |
| intro · notice | 공연 소개·유의 사항. null이면 구역을 숨긴다 |
| contact { phone, link } | 공연 문의. 둘 다 없으면 구역을 숨긴다 |
| concert { title, genres, performDate, startTime, endTime, region, place, address, posterImageUrl, teams[] } | 공연 정보, 출연 순서와 셋리스트(눌러서 펼침), 장소 |
| invitedBands[] | 2단계 초대 밴드 칩 + `선택 안함` |

## 신청 `POST /api/v1/public/ticket-pages/{slug}/bookings`

본문: `quantity, name, phone, payType, depositorName, invitedBandId, password, passwordConfirm, privacyAgreed`.
응답의 `status`로 완료 화면을 고른다: `PAYMENT_PENDING` 입금 계좌, `ONSITE` 현장 결제 안내, `PAID` 무료.

| code | 상황 | 웹 처리 |
| --- | --- | --- |
| BOOKING_002 | 남은 수량 초과 | 안내 후 공연 정보를 다시 읽고 1단계 (입력 유지) |
| BOOKING_001 | 일시중지·마감 | 안내 후 공연 페이지 |
| BOOKING_003 | 같은 번호로 이미 신청 | 안내 후 공연 페이지 (내 티켓 보기 링크) |
| BOOKING_005 | 출연 밴드가 아님 | 공연 정보를 다시 읽고 2단계, 초대 밴드를 `선택 안함`으로 |
| TICKET_001 | 페이지 없음 | 공연 페이지 (없는 링크 안내) |
| COMMON_004 · BOOKING_004 · 그 밖 | 입력 오류 | 안내 후 1단계 |
| (응답 없음) | 네트워크 | **다시 시도**는 같은 본문을 다시 보낸다. 첫 요청이 저장됐어도 서버가 BOOKING_003으로 막는다 |

요청 중에는 키패드를 막아 같은 신청을 두 번 보내지 않는다. 요청 중 화면을 떠나면 늦은 응답으로 완료 화면에 끌고 가지 않는다.

## 서버·Figma와 다른 점 (PR에서 확인 요청)

1. **동의 필드가 하나다.** spec의 필수 동의는 3개(수집·이용, 제3자 제공, 만 18세)인데 서버는 `privacyAgreed` 하나다. 웹은 3개를 모두 체크해야 다음으로 넘어가고 `true`를 보낸다. 동의 항목별 기록이 필요하면 BE 필드가 필요하다.
2. **동의 전문.** 수집·이용 동의 "보기"는 PM이 공유한 Notion 전문을 새 창으로 연다 (2026-12-14, `features/tickets/audienceLinks.ts`). 제3자 제공 동의는 받은 문서가 없어 spec 요약으로 만든 초안이다 (`features/tickets/consentText.ts`). 제3자 제공 전문도 필요하다.
3. **주최 밴드 구분이 없다.** spec은 제3자 제공 전문에 공연명·주최 밴드·참여 밴드를 채우라고 하지만 응답 `teams`에 주최 표시가 없어 참여 밴드 전체를 적는다.
4. **개인정보처리방침 주소가 없다.** 약관 API(`GET /terms`)는 로그인이 필요하고 앱 가입 약관만 준다. 공개 주소가 정해질 때까지 하단 링크를 숨긴다 (`features/tickets/audienceLinks.ts`).
5. **만 14세 → 만 18세.** Figma 2단계는 `만 14세 이상`이지만 spec(만 18세)을 따랐다.
6. **현장 결제 완료 문구.** Figma 2216:136720은 온라인 화면 문구가 남아 있어 제목을 `공연 당일 현장에서 결제해 주세요.`, 상태를 `현장 결제`로 바꿨다. 부제 `입금이 확인되어야 … QR 티켓이 열려요`는 Figma대로 두었으나, Swagger상 현장·무료는 QR을 바로 발급하므로 문구 확인이 필요하다.
7. **무료 공연 완료 화면**은 Figma가 없어 계좌·결제 정보를 빼고 `공연 당일 내 티켓을 보여 주세요.`로 만들었다.
8. **지도.** 응답에 좌표가 없어 지도를 그리지 않고 주소로 네이버 지도 검색을 새 창으로 연다.
9. **신청 마감 일시.** 별도 필드가 없어 공연 시작 일시를 보여준다 (서버는 공연 시작이 지나면 CLOSED).
10. **셋리스트 카드의 밴드 사진·장르·인원**(Figma `락, 인디 | 4명`)은 응답에 없어 회색 원과 밴드 이름만 보인다.
11. **토큰에 없는 색.** 상태 태그의 보라색(Figma purple-200/900)과 비활성 다음 버튼의 Primary/Tint(#2E4201)는 토큰이 없어 공통 Tag `filled`, 공통 버튼 비활성 색을 썼다. 매진(판매 중 + 남은 수량 0) 버튼 문구 `남은 티켓이 없어요`는 임의로 정했다.
12. **CORS.** 2026-12-14 dev API가 배포된 dev 웹(`https://dev-ticket.highfive-app.link`, `https://highfive-5th-client.pages.dev`)과 미리보기 주소를 허용한다([ci-cd.md 웹 배포](../ci-cd.md#웹-배포-cloudflare-pages)). `localhost`는 허용하지 않아 `pnpm dev`는 vite 프록시로 부른다.
13. **서버 데이터 라이브러리.** 첫 API 연동 기능이지만 호출이 두 개뿐이라 TanStack Query 없이 `useEffect` + `useState`로 만들었다 (web-architecture.md 3절).

## 직접 확인

`apps/web`에서 `pnpm dev`를 실행하고 아래 주소를 연다. 목업은 dev 서버에서만 켜진다 (`tools/devMockApi.ts`).

| 주소 | 확인할 것 |
| --- | --- |
| `/t/dev-mock` | 셋리스트 펼치기, 신청 → 1·2·3단계 → 온라인/현장 완료, 계좌·금액·링크 복사 |
| `/t/dev-mock-free` | 가격 `무료`, 입금 시점·입금자명 없이 신청 |
| `/t/dev-mock-paused` · `/t/dev-mock-closed` · `/t/dev-mock-soldout` | 안내와 꺼진 신청 버튼 |
| `/t/dev-mock` + 연락처 `010-0000-0000` | 이미 신청한 번호 안내 |
| `/t/<실제 slug>` | dev 서버 실제 데이터. 주최 대표자가 앱에서 신청 페이지를 만든 링크 |

비밀번호 단계는 화면 키패드와 키보드 숫자·Backspace 모두 된다. 브라우저 뒤로는 앞 단계로, 1단계에서는 공연 페이지로 간다.
