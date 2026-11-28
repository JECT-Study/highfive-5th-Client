# JECT-174 개발 전용 현장 신청

구현 기준은 게시된 #32의 `3bb2a1d`다. J166/167/168은 미게시라는 이번 작업 지시를 따른다.
그 작업 사본을 읽거나 복사하지 않았다. API·SDK·실제 관객 웹은 추가하지 않았다.
인수 조건은 `~/dori-lanes/hf-entry/evidence/JECT-174/acceptance.md`와
`~/dori-lanes/hf-entry/evidence/implementation-handoff.md`를 읽었다.

이번 최종 수정에서는 요청에 따라 QA·FVM·테스트·빌드·시뮬레이터·추가 캡처·
커밋·PR·자식 에이전트를 실행하지 않았다. 기존 캡처 7개는
`docs/screenshots/JECT-174/`에 있으며 이번 수정의 실행 검증과는 구분한다.
사용자의 이해·직접 확인·운영 준비를 완료로 판단하지 않는다.
자동 LSP의 패키지 해석 실패·진단 시간 초과는 정적 분석 통과 근거가 아니다.

## 선택 이유와 코드 연결

- `lib/features/entry/data/repositories/synthetic_entry_repository.dart`가 신청,
  티켓 단위, 입금 상태, 최초 입장 기록의 유일한 소유자다. 신청별 별도 writable
  명단을 만들지 않아 J172 검색과 J173 분모가 J171과 같은 데이터를 읽는다.
- `models/entry_ticket.dart`에 현장/온라인 구분과 밴드 ID를 추가했다. 기존 기본
  fixture의 수량·상태·이름과 기존 테스트는 그대로 둔다. 신규 현장 신청만 명시적
  버튼으로 추가된다. 기본 입금 확인 인원은 만료 티켓도 포함하는 기존 집계 그대로 3명이다.
- 신청 표식 열기는 원장이 발급한 객체만 준비한다. 별도의 합성 접수 명령이 2매의
  pending 신청을 만든다. 같은 객체 재호출은 같은 신청이고 닫힌 객체는 사용할 수 없다.
- 검토를 열 때도 입금은 바뀌지 않는다. 원장이 발급한 검토 객체와 최신 공연·행위자·
  세대·밴드·현장 채널·취소 상태를 모두 확인한 뒤 명시적 입금 확인만 confirmed로 바꾼다.
  직접 만든 객체, 온라인 대기 신청, 다른 원장 객체는 거절한다.
- 현장 입금 역할은 `_onsiteOperators`, 입장 역할은 기존 `_operators`로 분리한다.
  `demo-deposit-only`는 자기 밴드 현장 입금을 확인해도 입장·전체 현황·이름 검색은
  할 수 없다. `demo-other-band`는 다른 밴드 담당이다. 실제 서버 권한표가 아니다.
- `presentation/view_models/onsite_application_view_model.dart`가 열린 시트/검토의
  객체를 보관하며 오래된 버튼 콜백을 현재 단계와 비교한다. 원장 변경 통지를 받아
  권한 상실·계정/공연 전환·취소 시 상세와 검토 객체를 즉시 폐기한다.
  신청 취소도 표시 당시의 검토 객체를 전달한다. A의 오래된 버튼은 B 또는 같은
  신청의 새 검토를 취소하지 못한다.
- `presentation/views/entry_demo_view.dart`의 `EntryDemoRoot` 아래 전환 조립부가
  현장 화면과 기존 입장/검색 화면을 연결한다. 두 VM은 같은 라우트의 ProviderScope와
  원장을 계속 사용한다. J175 당일 카드도 이 조립부의 화면 전환 콜백에 연결하면 된다.
  별도 GoRoute나 독립 데모 저장소를 만들지 않았고 기존 dev 전용 경계도 그대로다.
- 확인 행의 액션은 `row.id`를 루트의 `onInspectBooking`에 전달한다.
  `EntryViewModel.openBooking` → 원장의 `inspectBooking`이 그 신청만 조회하고,
  `EntrySelection`은 해당 bookingId와 선택한 ticketId를 함께 보관한다.
  같은 이름의 첫 행으로 대체하지 않는다. 조회 결과 닫기/입장 후에는 기존 검색으로
  돌아가며, 일반 검색은 각 행에 합성 신청 ID를 줄바꿈 가능한 텍스트로 표시한다.
  이름·가짜 뒷자리·기본 fixture는 변경하지 않는다.
- 입금 완료 안내는 입장 여부를 단정하지 않는다. 현황은 계속 같은 원장에서 읽는다.
  실제 Router의 다른 화면이 위에 올라와 있으면 현장 화면의 PopScope도 그 화면의
  뒤로가기를 처리하지 않는다.
- `presentation/views/onsite_application_view.dart`는 기존 `AppBottomSheet`,
  `AppModalHeader`, `AppButton`, `AppNotice`, `QrListCard`, `DepositCheckCard`,
  `EntryStatusDisplay`와 theme 토큰을 사용한다.

## 부모의 순차 QA

명령은 `apps/mobile`에서 부모가 하나씩 실행한다. 이 문서는 통과 기록이 아니다.

```bash
fvm dart format lib/features/entry test/features/entry test/app/entry_router_test.dart
fvm flutter analyze
fvm dart run tool/check_imports.dart
fvm flutter test test/features/entry/data/repositories/onsite_application_repository_test.dart
fvm flutter test test/features/entry/presentation/view_models/onsite_application_view_model_test.dart
fvm flutter test test/features/entry/presentation/views/onsite_application_view_test.dart
fvm flutter test test/features/entry test/app/entry_router_test.dart
```

집중 테스트는 접수/확인의 멱등성, 표식/검토 취소, 닫힌 객체, 다른 밴드·공연·행위자·
같은 계정의 새 세대, 회수·취소, 온라인 신청 배제, 위조/다른 원장/폐기 객체,
입금 전파와 개별 입장, 통지 중 권한 회수, 마감 후 기존 입장을 다룬다.
위젯 테스트는 루트 CTA 연결·동일 원장 유지·반복 버튼·즉시 상세 폐기·뒤로가기를 다룬다.
기존 테스트를 변경하거나 약화하지 않았다.

첫 리뷰 수정에서는 `onsite_application_view_test.dart`에 두 신청 중 두 번째 확인 행의
정확한 조회/1매 입장(첫 신청 대기/확인 각각)과 과거 취소 콜백(A→B/A→새 A) 사례를 추가했다.
`test/app/entry_router_test.dart`에는 실제 `MaterialApp.router`에서 신청 표식·증빙 검토·
입장 선택 위 DEV 갤러리를 push한 뒤 시스템 뒤로가기로 원래 객체·원장·범위·선택을
보존하는 사례를 추가했다(직접 진입/갤러리 진입 각각). 이번 수정의 테스트·포맷·
분석도 실행하지 않았다. 부모가 순차 QA를 수행한다.

두 번째 리뷰 수정은 다음 경계를 보완한다. 레이아웃, 라우트/원장 수명,
캡처 키와 기존 수동 캡처 순서는 바꾸지 않았다.

- 취소는 VM의 현재 검토 객체 비교에 더해 원장 `cancelReviewedApplication`이
  실제 변경 직전에 발급한 검토 객체, 현재 scope/세대, 담당 밴드, 공연,
  현장 채널과 pending 상태를 검사한다. 화면 명령은 무조건 취소하는 외부 상태
  재현용 `cancelBooking`을 더 이상 사용하지 않는다.
- VM보다 먼저 등록한 실제 원장 리스너에서 권한 회수/세대 전환/다른 밴드 전환
  통지 도중 취소를 재진입시키는 테스트를 추가했다. VM에 과거 검토가 아직 남아
  있음을 확인하면서도 신청은 대기 상태로 보존되어야 한다.
- `closeApplicationSheet(request)`와 `closeTransfer(review)`는 표시 당시 객체가
  현재 객체와 같을 때만 닫는다. 닫기 버튼과 뒤로가기도 해당 객체를 캡처한다.
  과거 A의 닫기/뒤로가기 콜백으로 새 B의 시트·검토가 닫히지 않는 위젯 테스트와
  같은 신청의 새 검토 객체를 보존하는 VM 테스트를 추가했다.
- 접수 통지가 끝나면 원장은 최신 pending/confirmed/cancelled를 다시 읽는다.
  리스너가 입금을 확인했다면 접수 결과와 VM outcome은 confirmed, 현황은 0/5다.
  확인하지 않았다면 pending, 현황은 0/3이다. 같은 접수 콜백 재호출도 한 건만 유지한다.
  권한 상실/취소는 계속 거절한다. 저장소 반환값·VM 상태·입금/입장 집계를 각각 검증하는
  집중 테스트를 추가했으며 이번 수정에서도 실행하지 않았다.

최종 수정에서는 같은 접수의 재진입이 내부 pending으로 먼저 완료되지 않도록
VM의 진행 중 접수 명령을 잠근다. 리스너가 같은 request로 `createPending`을 다시
호출한 뒤 원장에서 입금을 확인해도 신청은 한 건이며 최종 outcome은 confirmed,
현황은 0/5다. 중간 pending 완료 안내도 발행하지 않는 집중 테스트를 추가했다.

검토는 일치하는 신청이 pending일 때만 유지한다. 외부 입금 확인 통지를 받으면
검토 객체를 폐기하고 confirmed 결과로 닫는다. 성공한 현장 신청 취소는 별도
`OnsiteVerdict.cancelled`와 `onsite_outcome_cancelled` 안내로 표시하며 denied와
구분한다. 자체 취소 통지 중에도 거절 안내를 중간 발행하지 않는다. 권한 상실,
발급 검토 폐기와 외부 취소의 거절 처리는 유지한다. 이 상태 전이와 사용자 표시를
보호하는 테스트를 추가했으며, 추가 리뷰·QA는 요청대로 수행하지 않았다.

## 캡처 절차와 안정된 키

부모가 준비한 dev 앱에서 `/dev/widgets` → `entry_demo_link` → `/dev/entry` →
`entry_onsite_application` 순서로 진입한다. 직접 `/dev/entry` 진입도 기존과 같다.
새 라우트 수명마다 신청 목록은 비어 있고 현황은 입장 0 / 입금 확인 3명이다.
각 키가 화면 밖이면 스크롤해서 노출한다. 기존 캡처 파일은 다음 경로에 있다.
기존 7개 캡처 단계의 키와 레이아웃은 유지하며, 이번 수정으로 캡처를 다시 만들지는 않았다.

| 기존 캡처 (`docs/screenshots/JECT-174/`) | 단계 키 |
| --- | --- |
| [01-empty.png](../../screenshots/JECT-174/01-empty.png) | `onsite_empty` |
| [02-application-marker.png](../../screenshots/JECT-174/02-application-marker.png) | `onsite_application_sheet`, `onsite_qr_placeholder` |
| [03-pending.png](../../screenshots/JECT-174/03-pending.png) | `onsite_outcome_pending` |
| [04-transfer-review.png](../../screenshots/JECT-174/04-transfer-review.png) | `onsite_transfer_review` |
| [05-confirmed.png](../../screenshots/JECT-174/05-confirmed.png) | `onsite_outcome_confirmed` |
| [06-search.png](../../screenshots/JECT-174/06-search.png) | `entry_search` |
| [07-admitted.png](../../screenshots/JECT-174/07-admitted.png) | `entry_complete` |

화면에서 기대 결과가 바뀐 사례는 세 가지다. 같은 접수 재진입 후 입금 확인은
pending이 아닌 confirmed로 완료된다. 외부 입금 확인은 열린 검토를 닫고
`onsite_outcome_confirmed`를 보여준다. 성공 취소는 거절 안내 대신
`onsite_outcome_cancelled`에서 취소 완료를 알린다. 일반 순서의 기존 7개 캡처
기대 결과는 그대로다.

| 단계 | 조작/캡처 키 | 예상 결과 |
| --- | --- | --- |
| 현장 목록 | `entry_onsite_application` → `onsite_page` | `onsite_empty`, 현황 0/3 |
| 신청 표식 | `onsite_open_sheet` → `onsite_application_sheet`, `onsite_qr_placeholder` | 글자만 있는 스캔 불가 사각형. 입장권/웹/링크 없음, 0/3 |
| 표식 닫기 | `onsite_close_sheet` 또는 뒤로가기 | 신청 0건, 0/3. 다시 열어도 접수 전에는 불변 |
| 명시적 합성 접수 | `onsite_create_pending` → `onsite_outcome_pending` | `onsite_row_demo-onsite-1` 1건, 2매 입금 대기, 0/3 |
| 모의 증빙 열기 | 위 행 안의 `DepositCheckCard` 액션 → `onsite_transfer_review` | 합성 증빙임을 표시, 입금 자동 확인 없음, 0/3 |
| 검토 취소 | `onsite_cancel_review` | 대기 상태, 0/3 |
| 모의 입금 확인 | 검토 다시 열기 → `onsite_confirm_deposit` | `onsite_outcome_confirmed`, 입장 여부는 단정하지 않음. 이 새 시나리오에서는 0/5 |
| 해당 신청 직접 조회 | `onsite_row_demo-onsite-1` 안의 확인 행 액션 → `entry_result`, `entry_guest_details` | 합성 신청 ID가 `demo-onsite-1`. 입장은 아직 실행하지 않으며 닫기/완료 후 기존 검색으로 복귀 |
| 이름 검색 | `onsite_lookup` → `entry_search` | 검색어 현장 합성 관객, `entry_search_booking_demo-onsite-1`, 0/5 |
| 개별 티켓 선택 | 위 검색 행의 상세/입장 액션 → `entry_result` | 선택만으로는 0/5 |
| 1매 입장 | `entry_confirm` → `entry_complete` | 1/5, 최초 입장 시각 기록 |
| 잔여 확인 | `entry_next_scan` | 같은 검색 행 잔여 1명. 남은 매수는 별도 선택 후 입장 |
| 같은 단위 재시도 | 부모 테스트에서 선택 객체/티켓 ID를 그대로 재사용 | 중복, 1/5 유지. 검색의 새 선택은 다른 미사용 단위이므로 별개 |
| 신규 접수 마감 | 현장 목록 `entry_dev_cases_toggle` → `onsite_close_sales` | `onsite_open_sheet` 비활성, 기존 확인 행과 `onsite_lookup` 유지 |
| 검토 중 회수 | 검토 `entry_dev_cases_toggle` → `onsite_revoke_review` | `onsite_denied`, 가명/검토 상세 제거, 과거 확인 콜백 무효 |
| 검토 중 취소 | 새 라우트에서 접수/검토 → DEV 패널 → `onsite_cancel_application` | 검토와 취소 행 제거, `onsite_outcome_cancelled` 취소 완료 안내, 0/3, 과거 확인 콜백 무효 |

두 신청 구분 캡처는 새 라우트에서 `onsite_open_sheet` → `onsite_create_pending`를
두 번 수행한다. `onsite_identity_demo-onsite-1`과 `onsite_identity_demo-onsite-2`가
같은 가명/가짜 뒷자리인 두 신청을 구분한다. 두 번째 행의 모의 증빙을 검토하고
`onsite_confirm_deposit`를 누른 뒤, **두 번째 확인 행 안의**
`이 신청의 입장 정보 확인` 액션을 누른다. `entry_result`의 `entry_guest_details`에서
합성 신청 `demo-onsite-2`, 티켓 `demo-onsite-2-unit-1`을 확인한다.
`entry_confirm` 한 번/같은 콜백 재호출 후 두 번째 신청만 1매 소비되어야 한다.
`entry_next_scan`으로 돌아온 일반 검색의
`entry_search_identity_demo-onsite-1`/`entry_search_identity_demo-onsite-2`와
`entry_search_status_demo-onsite-1`/`entry_search_status_demo-onsite-2`를 함께 캡처한다.
첫 신청은 잔여 2명 그대로다. 첫 신청이 대기라면 현황 1/5, 둘 다 확인했다면 1/7이다.
일반 검색 버튼 `onsite_lookup`도 유지하며, 여기서는 ID가 표시된 검색 행을 직접 고른다.

오버레이 뒤로가기 캡처는 신청 표식/검토/선택 중 하나를 연 상태에서 기존 DEV 갤러리를
그 위로 push한다(앱 DEV 띠 또는 부모의 Router 테스트). 시스템 뒤로가기 **한 번**으로
위 갤러리만 닫히고 `onsite_application_sheet`/`onsite_transfer_review`/`entry_result`와
현황이 그대로 남아야 한다. 다음 뒤로가기는 표식/검토를 닫고 현장 화면을 유지한다.
입장 선택은 기존 `entry_close_result`로 닫으면 같은 검색으로 돌아간다.
과거 A 취소 콜백 재호출은 자동 위젯 테스트에서 보관한 버튼 콜백으로 재현한다.

각 독립 거절/마감 사례를 초기화하려면 dev 입장 라우트를 나갔다가 다시 진입한다.
앱 전체의 로그인이나 실제 데이터를 초기화하는 절차는 아니다.
계정/밴드/공연 전환·deposit-only 사례는 집중 단위 테스트에서 원장 `activate`로
검증하며, 임의의 운영 역할 선택 UI를 추가하지 않았다.

## 한계와 장애 확인 순서

합성 신청은 고정 2매이고 가명·가짜 네 자리·고정 UTC 시계/만료만 사용한다.
신청 표식은 기존 결과 화면처럼 스크롤 내부 시트로 표시한다. 실제 QR,
관객 웹, 이체 증빙, 금액/계좌, 실제 권한, 다중 기기, 서버 트랜잭션은 구현하지 않는다.
현장 판매 마감은 신규 접수만 차단한다. 마감 전에 열린 시트도 접수 시 최신 마감을
다시 검사하며 이미 접수한 신청의 입금 확인이나 확인된 티켓의 입장은 별도 자격으로 판단한다.

수치가 틀리면 `EntryBooking.channel/bandId/status` → 원장의 현재 `EntryScope`와
두 역할 맵 → 같은 루트 ProviderScope/구독 → 기존 `totals/search/admit` 순서로 확인한다.
권한 회수 후 상세가 남으면 onsite VM `_refresh`와 오래된 객체 비교부터 확인한다.
접수부터 입금까지 통과해도 실제 입장은 기존 J171 `EntryViewModel.confirm`에서만
소비되어야 한다. 자동 QA, 포맷, UI/접근성/텍스트 넘침, dev/prod 실제 표면 검증은
부모의 실행 결과가 추가되기 전까지 미확인이다.
