# JECT-175 홈 운영 카드

## 실제 공연 확인

일반 dev·prod 빌드의 `/home`에서 참여 중인 공연을 확인한다. 첫 카드는 서버가 정렬한 첫 번째 공연이다. 여러 공연이 있으면 카드를 옆으로 넘기고, 한 페이지를 넘으면 다음 목록에서 고른다. 마지막 공연 다음에는 새 공연을 만드는 카드가 있다. [내 공연 API](../api/my-concerts.md)

| 확인할 상황 | 기대 결과 |
| --- | --- |
| 티켓 미개설 | [개설 전 카드](https://www.figma.com/design/OQPKg0ar0MPA6GXYKMomWW/?node-id=2217-123799)의 배지는 ‘티켓 판매 전’이다. 티켓 페이지가 없으면 목록 상태가 판매 중이어도 판매 전으로 표시하고, 판매 중은 실제 티켓 페이지 응답이 열려 있을 때만 쓴다. 참여 밴드와 실제 팀 수를 표시하고 공고가 모집 중이며 서버가 빈자리를 확인한 경우에만 모집 중 칸을 붙인다. 상세 응답에서 주최 대표자로 확인한 경우에만 생성 버튼을 노출한다. 당일 미개설은 별도로 표시한다. |
| 개설된 티켓 페이지 | 공연 전에는 판매 중·일시중지·마감 상태를 서버 응답대로 표시한다. 라인업에 있는 참여 팀만 세고 빈자리는 제외한다. 신청은 취소를 제외한 신청 건수, 입금 대기는 대기 건수다. 다음 일정의 조회 범위는 이번 달이다. [티켓 관리](../api/ticket-page.md) · [공연 일정](../api/concert-schedule.md) |
| 공연 당일 | 한국 날짜 기준 제목은 ‘다음 공연까지 D-day’다. 티켓을 개설했다면 배지는 판매 상태와 관계없이 ‘공연 당일’로 유지하고 입장 예정·입금 대기·입장 완료를 명 단위로 표시한다. 홈이 보이는 동안 선택한 공연의 입장 현황과 대기 매수를 각각 30초마다 갱신한다. 판매 한도를 초과하면 경고를 표시한다. **현장 입장 시작**을 누르면 입장 권한을 다시 확인하고 스캐너를 연다. 스캐너 아래에서 이름이나 휴대폰 끝 네 자리로 관객을 찾는다. 검색에서 뒤로 가면 스캐너로, 스캐너를 닫으면 홈으로 돌아온다. 판매 중이면 **티켓 신청 페이지 QR**으로 관객용 QR을 연다. 판매 일시중지·마감 시에는 신청 QR 자리에 상태 안내가 보인다. [현장 입장](../api/concert-entry.md) |
| 권한 회수·조회 실패 | 공연 참여 권한이 회수되면 운영 수치와 바로가기를 숨긴다. 다시 시도하면 내 공연 목록도 갱신한다. 당일 입금 대기 명단만 거절되거나 연결이 끊기면 대기 칸에 미확인과 사유를 표시한다. 입장 현황을 조회한 담당자는 계속 스캔할 수 있다. |
| 상세·입장 화면에서 홈 복귀 | 현재 페이지와 선택한 공연을 다시 읽는다. 한국 자정에는 진행 중 목록을 새로 읽어 이력으로 넘어간 공연을 제외한다. |

### 새로고침과 스크롤 확인

- 홈에서 두 번째 공연으로 넘긴 뒤 당겨서 새로고침한다. 목록과 운영 정보가 서로 다른 시점에 도착해도 선택한 공연과 그 수치는 새 응답이 올 때까지 유지된다. 참여 권한이 사라진 경우에는 수치와 바로가기가 사라진다.
- 공연 상세 정보 탭을 당겨서 새로고침한다. 참여 밴드만 바뀌면 같은 좌표의 지도는 그대로 남아야 한다. 위치 수정 후에는 새 좌표에 핀이 찍히는지 확인한다.
- 티켓 관리에서 팀과 상태를 선택하고 검색어 중간에 커서를 놓는다. 가로 필터 끝의 새로고침을 누르면 명단과 커서 위치가 유지되고 전체 연락처와 입금 선택이 사라진다. 갱신 전 확인 창에서 새 명단에 입금 처리를 할 수 없어야 한다.

### 당일 집계 확인

| 항목 | 계산과 확인 방법 |
| --- | --- |
| 입장 예정 | 입금 확인된 티켓 중 아직 입장하지 않은 인원으로 계산한다. 입장 현황의 `confirmedCount`가 17명이고 `enteredCount`가 4명이면 13명이다. 현장 결제 신청은 첫 입장으로 해당 신청의 입금이 확인되면 반영된다. |
| 입금 대기 | `PAYMENT_PENDING` 상태로 조회한 신청의 `quantity`를 합산한다. 2매와 3매 신청이 하나씩 있으면 5명이다. 서버가 0건과 빈 명단을 함께 반환하면 0명이다. |
| 입장 완료 | 입장 처리한 QR 수인 `enteredCount`를 사용한다. 다매 신청에서도 한 명이 입장하면 1명씩 증가한다. |

대기 명단 조회를 지연시키면 입금 대기는 ‘확인 중’으로 보이고 현장 입장 시작은 입장 현황을 확인한 즉시 활성화된다. 대기 목록의 건수와 실제 내려온 행 수가 다르거나 매수가 잘못되면 ‘미확인’이 보인다. 입장 완료가 입금 확인보다 크면 예정 인원만 ‘미확인’이 된다. 수치가 예상과 다르면 선택한 공연의 날짜, 입장 현황의 두 매수, 대기 명단 응답의 상태와 수량 순서로 확인한다. [현장 입장 API](../api/concert-entry.md) · [관객 명단 API](../api/ticket-page.md)

## 개발용 합성 데모 기록

아래는 기존 합성 데모를 검증하기 위한 기록이다. 데모는 dev `/dev/home`에서 열 수 있다. 하단 탭 재선택까지 확인하려면 `--dart-define=MOCK_CONCERT=true`로 실행한다.

기준은 공개된 #34 `09844a3`이다. 이 문서는 실행 결과가 아니다.
빌드, FVM, 테스트, 시뮬레이터, 캡처를 이 작업에서 실행하지 않았다.
자동 첨부된 LSP는 이 워크트리의 Flutter 패키지를 찾지 못했다.
포맷·분석·단위/위젯/라우터 테스트 및 시각 대조는 부모 세션이 수행한다.

## 연결과 선택 이유

- `apps/mobile/lib/app/router.dart`: 인증된 dev `/home`은 `DevHomeDemo`,
  prod `/home`은 기존 빈 `HomeView`이다. 일반 경로의 인증 redirect는 유지한다.
  인증 없는 프리뷰는 dev에만 등록한 `/dev/home`이다.
  `/dev/widgets`의 `home_demo_link`로도 접근한다.
- `apps/mobile/lib/app/dev_home_demo.dart`: 경로 인스턴스별 원장 소유자,
  인증 세션별 폐기, 홈/현장 신청/입장 콜백 조립을 담당한다.
  화면 이동은 같은 원장 안의 표면 전환이다. 다른 경로 인스턴스는 공유하지 않는다.
  세션 통지는 기존 원장을 렌더 전에 폐기한다.
  원장 변경, 공연·담당자 변경 및 표면 전환은 이전 홈 콜백을 무효화한다.
- `apps/mobile/lib/features/home/presentation/views/home_view.dart`:
  카드와 dev 조작 슬롯만 받는다. entry 기능을 import하지 않는다.
- `apps/mobile/lib/features/home/presentation/widgets/home_concert_card.dart`:
  기존 shared `HomeShowCard`의 ticket/summary/dDay를 재사용한다.
  판매 전은 밴드, 판매 중은 신청 **건수**/대기 **건수**/다음 일정,
  당일은 입장/입금 확인 **인원**과 두 동작을 표시한다.
- `apps/mobile/lib/features/home/models/home_show_phase.dart`:
  주입된 UTC 시각에 9시간을 더해 KST 날짜를 비교한다.
  기기 현재 시각·시간대·타이머를 사용하지 않는다.
- `apps/mobile/lib/features/entry/data/repositories/synthetic_entry_repository.dart`:
  새 `applicationTotals`는 기존 원장에서 취소를 제외한 신청과 대기를 센다.
  기존 `totals`, 현장 접수, 모의 입금, 개별 티켓 입장 명령을 그대로 공유한다.
  전체 현황 권한은 기존 입장 담당 범위를 따른다는 **합성 정책**이다.
  자기 밴드의 현장 입금 권한만 가진 담당자에게 전체 집계를 제공하지 않는다.

Layout: 기존 홈 제목 아래 공통 카드 하나, 별도 접이식 DEV 사례 조작.
실제 운영 카드에는 시안 외 메뉴를 추가하지 않는다.
서버·카메라·실제 QR·계좌·결제·영속 저장은 연결하지 않는다.
프리뷰 종료 시 원장을 버리며, 실제 서버 권한표나 날짜 정책을 확정하지 않는다.

## 캡처 키와 정확한 상태

각 캡처는 부모가 최종 변경 소스의 실제 렌더를 확인한 뒤 생성한다.
최소 320 폭에서 네 상태를 확인한다. 캡처 전 사례 패널을 접고 카드가 보이도록
위로 스크롤한다. 공통 펼침/접힘 키는 `entry_dev_cases_toggle`이다.

| 파일명 제안 | 사례 버튼 키 | 카드 키 | 고정 UTC → KST | 기대 |
|---|---|---|---|---|
| `175-before-sales.png` | `home_case_beforeSales` | `home_card_beforeSales` | 2026-11-19 00:00 → 09:00 | 두 합성 밴드와 프로필 자리, 집계 없음 |
| `175-selling.png` | `home_case_selling` | `home_card_selling` | 2026-11-27 14:59 → 23:59 | 신청 3건, 대기 1건, 11.28 리허설 |
| `175-day-open.png` | `home_case_dayOpen` | `home_card_dayOpen` | 2026-11-28 09:30 → 18:30 | 공연 19:00, 입장 18:00, 입장 0명/확인 3명, 두 동작 |
| `175-day-closed.png` | `home_case_dayClosed` | `home_card_dayClosed` | 위와 같음 | 신청 마감 비활성, 현장 입장 활성 |
| `175-home-return.png` | 아래 왕복 절차 | `home_card_dayOpen` | 위와 같음 | 입장 1명/확인 5명 |

판매 전후 프레임은 각각 `2217:123781`, `2217:123548`,
당일/마감 프레임은 `2217:123815`, `2217:123872`다.
이 작업에서 Figma를 재캡처하지 않았으며 부모가 조사한 프레임과
acceptance/handoff를 표시 계약으로 사용했다. 픽셀 일치는 미검증이다.

기존 J171 원장의 확인 티켓 3매에는 만료 사례 1매가 포함된다.
따라서 이 기준 HEAD의 분모는 2가 아닌 **3**이다. 만료 티켓은 입장할 수 없지만
기존 집계의 확인 상태 정책은 바꾸지 않았다.

## 홈 → 모의 입금 → 입장 → 홈

1. 새 dev `/dev/home` 또는 인증된 dev `/home`에 진입한다.
   초기 `home_card_dayOpen`은 0명/3명이다.
2. 카드의 약한 버튼 `현장 신청 QR`을 누른다.
   `onsite_application_sheet`와 `onsite_qr_placeholder`만 열린다.
   표식을 열거나 닫아도 신청/확인/입장 수는 바뀌지 않는다.
3. `onsite_create_pending`으로 합성 신청 2매를 접수한다.
   `onsite_row_demo-onsite-1` 행의 버튼으로 모의 이체 검토를 연다.
   아직 확인 인원은 3명, 입장 인원은 0명이다.
4. `onsite_confirm_deposit`을 누른다. 확인 인원만 5명이 된다.
   같은 행의 버튼으로 해당 신청의 입장 상세를 연다.
5. `entry_confirm`으로 한 매를 입장 처리한다. `entry_complete`가 보인다.
   `entry_search_back`으로 검색을 닫고 `entry_back`으로 홈에 돌아온다.
   `home_card_dayOpen`은 1명/5명이다. 같은 확정 콜백을 다시 호출해도 유지한다.
6. 판매 중 사례로 바꾸면 신청 4건/대기 1건이다.
   신청 하나의 2매를 2건으로 세지 않는지 확인한다.

## 경계·권한·격리

- `home_case_selling`의 KST 23:59에서 `home_case_midnight`의
  UTC 2026-11-27 15:00/KST 11-28 00:00으로 바꾸면 당일 카드가 된다.
- 판매 중 `home_empty_schedule`을 누르면 다음 일정만 `일정 없음`이다.
- `home_actor_demo-deposit-only`: 전체 수치 없음, 신청 QR 가능, 현장 입장 불가.
  `home_actor_demo-denied`: 수치 없음, 두 동작 불가.
  `home_actor_demo-operator`: 전체 현황과 두 동작 복구.
- `home_other_concert`: 이전 공연 수치가 사라지고 권한 없는 다른 공연이 보인다.
  같은 버튼으로 복귀해도 이전 콜백은 현재 범위의 권한이 아니다.
- 열린 신청에서 기존 `onsite_close_sales` 사례를 실행하거나 홈 마감 사례로 바꾼다.
  신규 접수는 막히고 이미 확인된 티켓 입장은 가능해야 한다.
- `/home`에서 변경 후 별도 `/dev/home`을 push하면 새 0명/3명 원장이다.
  pop하면 기존 홈의 변경 수치가 유지된다. 별도 `/dev/entry`도 독립 원장이다.
  로그아웃/계정 변경/인증 상태 갱신 시 기존 원장은 폐기한다.
- prod `/home`, prod `/dev/home`, prod `/dev/entry`에는 합성 카드·원장을 노출하지 않는다.
  로그아웃 상태의 일반 `/home` 및 `/shows/.../entry`는 기존 인증 흐름을 따른다.

## 부모가 실행할 검증과 문제 확인 순서

새 테스트:

- `apps/mobile/test/features/home/models/home_show_phase_test.dart`
- `apps/mobile/test/features/entry/data/repositories/home_application_totals_test.dart`
- `apps/mobile/test/app/dev_home_demo_test.dart`

기존 entry 원장/VM/위젯/라우터 회귀와 함께 포맷, import 검사, analyze를 순차 실행한다.
새 테스트의 실행·red/green·화면 검증은 모두 미확인이다.
실패 시 `applicationTotals`의 건수 단위 → 기존 `totals`의 매수 단위 →
`DevHomeDemo`의 경로/세션 소유권 → 최신 scope/revision 가드 순서로 확인한다.
UI는 공통 카드와 토큰만 재사용했으나 320 폭의 글자 생략과 접근성은 실제 렌더 확인이 필요하다.

## 1차 지적 수정 인계

이번 수정도 빌드·FVM·테스트·캡처를 실행하지 않았다. 부모가 정리한 lint 변경을
기준으로 수정했다. 자동 LSP는 여러 파일에서 새 진단 대기 시간이 초과되었고,
shared 카드에는 기존 `?body` 구문의 진단을 반환했다. 실제 SDK 분석 결과는 아니다.

- `app/dev_home_demo.dart`: 홈 복귀 전에 `closeSearch()`로 입장 선택과 결과를 버린다.
  원장은 유지하므로 입금·입장 집계는 보존한다. `ready()`는 mounted/current 확인을
  통과한 뒤에만 provider를 읽는다.
- 같은 파일에서 실제 GoRouter 최상위 leaf의 `pageKey`와 자기 경로 인스턴스를
  비교한다. delegate 변경은 `ListenableBuilder`로 관찰하며, 기능 화면에는
  `isActive` 콜백만 전달한다. 다른 탭이나 루트 갤러리 아래의 홈은 뒤로가기를 소비하지 않는다.
  설치된 `go_router-18.1.2/lib/src/match.dart`의 `lastOrNull`/`pageKey`를 읽어
  shell 내부 leaf 및 push 인스턴스 식별을 확인했다. 새 경로는 추가하지 않았다.
- `features/entry/presentation/views/{entry_demo_view,onsite_application_view}.dart`:
  시스템 뒤로가기와 오래된 화면 콜백은 mounted와 전경 여부를 검사한다.
  자기 밴드 입금은 계속 허용하고, 입장 권한이 없으면 `onsite_lookup`과
  확인된 현장 행의 입장 버튼을 비활성화한다.
- `shared/widgets/home/home_show_card.dart`와 `home_concert_card.dart`:
  다음 일정은 숫자 3등분 칸에서 제거하고, 카드 내부의 독립 Wrap 줄에 표시한다.
  `home_next_schedule`과 `home_next_schedule_value`로 캡처 대상을 식별한다.
  shared 옵션 `nextSchedule`의 기본값은 null이며 기존 소비자의 렌더는 유지한다.

`apps/mobile/test/app/dev_home_demo_test.dart`에 같은 프레임/폐기 후 확정 콜백,
다른 탭·폐기된 경로의 이동 콜백, 입금 전용 담당자의 버튼, 실제 `MaterialApp.router`의
인증 홈→신청 시트/입장 선택→루트 갤러리→시스템 뒤로가기 회귀를 추가했다.
320 폭 판매 상태는 실제 `RenderParagraph.didExceedMaxLines`, 마지막 글자의
렌더 박스와 카드 안의 경계를 검사한다. 데이터 필드만 검사하는 테스트가 아니다.
prod 라우터와 prod 홈은 이번 수정에서 바꾸지 않았고 기존 dev/prod 분기 테스트도 유지했다.
실행 통과는 부모가 확인해야 한다.

바뀐 캡처와 새 회귀 증거:

| 파일 | 변화/정확한 조작 |
|---|---|
| `175-selling.png` (320 폭 재캡처) | 신청/대기 두 숫자 칸 아래 `home_next_schedule_value`의 일정 전체가 보여야 한다. 빈 일정 사례도 같은 줄에서 확인한다. |
| `175-onsite-deposit-only.png` (추가) | `home_actor_demo-deposit-only`→신청 QR→접수→모의 입금 확인 후 `onsite_row_demo-onsite-1`의 입장 버튼과 `onsite_lookup`이 비활성이다. 모의 입금 버튼은 그 전 단계에서 활성이다. |
| `175-home-discarded-selection.png` (추가) | 새 원장에서 현장 입장→`entry_case_guest_1`→확정하지 않고 `entry_back`. 홈은 0명/3명이며 과거 확정 콜백을 호출해도 유지한다. |
| `175-home-overlay-return.png` (추가) | 인증된 `/home`→신청 QR 시트→DEV 갤러리 push→시스템 뒤로가기 1회. `onsite_application_sheet`가 같은 request로 남는다. 다음 뒤로가기에서만 시트가 닫힌다. |
| `175-entry-overlay-return.png` (추가) | 인증된 `/home`→현장 입장→예시 티켓 선택→DEV 갤러리 push→시스템 뒤로가기. `entry_result`와 동일 선택이 남는다. |

판매 전·당일·판매 마감 카드와 정상 입장 후 홈 복귀의 수치/배치는 이번 수정으로
바뀌지 않는다. 위 캡처들은 아직 생성하지 않았다.

## 2차 지적 수정 인계

부모가 일정 캡처를 이미 교체했다고 알렸다. 이번 수정은 일정 레이아웃과
`home_next_schedule`/`home_next_schedule_value`를 변경하지 않는다.
빌드·FVM·테스트·캡처·커밋은 이번에도 실행하지 않았다.

### 호출 순간의 전경과 권한

`features/entry/presentation/views/{entry_demo_view,onsite_application_view}.dart`의
`guarded`는 콜백이 실제 호출될 때 mounted·전경 여부를 검사한다.
접수/모의 입금/입장뿐 아니라 시트 닫기, 검토 시작·취소, 신청 취소, 권한 회수,
판매 마감, 검색·선택·다음 스캔, 목록 이동에도 적용한다.
`app/dev_home_demo.dart`는 전역 경로뿐 아니라 현재 내부 표면도 동적으로 비교한다.
홈 탭을 누른 같은 프레임에 과거 화면이 아직 mounted여도 명령을 실행하지 않는다.
원장의 권한·판매 상태·선택 토큰 재검사는 그대로 유지한다.

### 마감 뒤 기존 신청 확인

- 입장 겸임 담당자: 마감 홈의 기존 `현장 입장` → `entry_scan` 대기 화면의
  기존 키 `entry_onsite_application` → `onsite_page` 목록.
- 입금 전용 담당자: `home_card_dayClosed`의 주 버튼을 `현장 신청 목록`으로 표시하고
  같은 `onsite_page` 목록으로 직접 이동한다. 입장 명령 권한은 추가하지 않는다.
- 두 경로 모두 신청 시트를 새로 열지 않는다. `onsite_open_sheet`는 비활성이며
  카드의 `현장 신청 마감`도 비활성이다. 기존 pending 행만 검토·확인할 수 있다.
  `onsite_row_demo-onsite-1` → `onsite_transfer_review` → `onsite_confirm_deposit`는
  같은 원장을 쓰고 입금 확인 후에도 입장은 0명이다.

### 현재 홈 탭 재선택

`app/main_shell.dart`의 `onReselectHome`은 현재 선택된 홈 탭을 다시 눌렀을 때만
발생한다. `app/router.dart`는 dev `/home`에만 이벤트를 연결한다.
다른 탭에서 홈으로 돌아오는 일반 이동은 내부 상태를 보존한다.
prod는 콜백을 연결하지 않으며 기존 `goBranch` 동작을 유지한다.

`DevHomeDemo._returnHome`은
`OnsiteApplicationViewModel.discardDraft()`로 임시 request/review 토큰과 안내를 버리고,
`EntryViewModel.closeSearch()`로 검색·선택·결과를 버린 뒤 홈 카드를 보여 준다.
원장 객체, 이미 접수된 pending/confirmed 행, 입장 기록과 판매 마감은 유지한다.
별도 `/dev/home` 프리뷰는 이 shell 이벤트에 연결하지 않는다.

### 추가 회귀와 캡처 영향

`apps/mobile/test/app/dev_home_demo_test.dart`에 다음을 추가했다. 모두 미실행이다.

- 실제 인증 `/home`에서 루트 갤러리/다른 하단 탭으로 가린 상태의
  create/review/list/entry/scan 콜백을 호출하고 VM·원장 불변을 확인한다.
- 입장 겸임/입금 전용 담당자별로 홈→pending 접수→마감→홈→기존 행 검토·확인을
  왕복하고 신규 접수 거부와 동일 원장 객체를 확인한다.
- 실제 하단 홈 탭을 눌러 draft/review/selection을 폐기한다.
  같은 프레임의 과거 콜백과 원장의 이전 토큰도 사용할 수 없어야 한다.
  기존 dev/prod 테스트에서도 홈·다른 탭 재선택을 실제로 누른다.

새 위젯 키는 추가하지 않았다. 변경/추가 캡처 대상은 다음과 같다.

| 파일명 제안 | 키·조작·시각 변화 |
|---|---|
| `175-closed-deposit-only.png` | 입금 전용 담당자로 접수→마감→홈. `home_card_dayClosed`의 주 버튼이 활성 `현장 신청 목록`이다. 신청 QR을 활성화한 것이 아니다. |
| `175-entry-waiting.png` | 입장 겸임 담당자의 홈→현장 입장. `entry_scan`에서 기존 `entry_onsite_application` 목록 이동 버튼이 보인다. 라벨은 `DEV · 현장 신청 목록 및 모의 입금 확인`이다. |
| `175-closed-existing-list.png` | 위 경로로 `onsite_page`에 재진입. `onsite_open_sheet` 비활성, `onsite_row_demo-onsite-1`의 기존 pending 행과 모의 입금 검토는 활성이다. |
| `175-home-tab-reset.png` | 인증 `/home`의 신청 시트/검토/입장 선택에서 하단 `홈` 재선택. `home_card_dayOpen` 복귀, 임시 시트·선택 없음, 이미 접수한 행과 집계는 유지한다. |

판매 전·판매 중·일반 담당자의 당일/마감 카드 배치는 그대로다.
이 캡처들은 부모가 최종 소스에서 생성해야 하며, 여기에는 새 렌더 검증 결과가 없다.
