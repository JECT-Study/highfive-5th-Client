# JECT-174 개발 전용 현장 신청

구현 기준은 게시된 #32의 `3bb2a1d`다. J166/167/168은 미게시라는 이번 작업 지시를 따른다.
그 작업 사본을 읽거나 복사하지 않았다. API·SDK·실제 관객 웹은 추가하지 않았다.
인수 조건은 `~/dori-lanes/hf-entry/evidence/JECT-174/acceptance.md`와
`~/dori-lanes/hf-entry/evidence/implementation-handoff.md`를 읽었다.

구현은 완료했으나 실행 QA는 미실행이다. 요청에 따라 FVM·테스트·빌드·시뮬레이터·
캡처·커밋·PR·자식 에이전트를 실행하지 않았다. 사용자의 이해·직접 확인·운영 준비도
완료로 판단하지 않는다. 자동 LSP는 이 작업 사본에서 Flutter/Riverpod 패키지를
해석하지 못했으므로 정적 분석 통과 근거로 사용할 수 없다.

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
- `presentation/views/entry_demo_view.dart`의 `EntryDemoRoot` 아래 전환 조립부가
  현장 화면과 기존 입장/검색 화면을 연결한다. 두 VM은 같은 라우트의 ProviderScope와
  원장을 계속 사용한다. J175 당일 카드도 이 조립부의 화면 전환 콜백에 연결하면 된다.
  별도 GoRoute나 독립 데모 저장소를 만들지 않았고 기존 dev 전용 경계도 그대로다.
- `presentation/views/onsite_application_view.dart`는 기존 `AppBottomSheet`,
  `AppModalHeader`, `AppButton`, `AppNotice`, `QrListCard`, `DepositCheckCard`,
  `EntryStatusDisplay`와 theme 토큰을 사용한다.

## 부모의 순차 QA

명령은 `apps/mobile`에서 부모가 하나씩 실행한다. 이 문서는 통과 기록이 아니다.

```bash
fvm dart format lib/features/entry test/features/entry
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

## 캡처 절차와 안정된 키

부모가 준비한 dev 앱에서 `/dev/widgets` → `entry_demo_link` → `/dev/entry` →
`entry_onsite_application` 순서로 진입한다. 직접 `/dev/entry` 진입도 기존과 같다.
새 라우트 수명마다 신청 목록은 비어 있고 현황은 입장 0 / 입금 확인 3명이다.
각 키가 화면 밖이면 스크롤해서 노출한다. 캡처 파일은 아직 없다.

| 단계 | 조작/캡처 키 | 예상 결과 |
| --- | --- | --- |
| 현장 목록 | `entry_onsite_application` → `onsite_page` | `onsite_empty`, 현황 0/3 |
| 신청 표식 | `onsite_open_sheet` → `onsite_application_sheet`, `onsite_qr_placeholder` | 글자만 있는 스캔 불가 사각형. 입장권/웹/링크 없음, 0/3 |
| 표식 닫기 | `onsite_close_sheet` 또는 뒤로가기 | 신청 0건, 0/3. 다시 열어도 접수 전에는 불변 |
| 명시적 합성 접수 | `onsite_create_pending` → `onsite_outcome_pending` | `onsite_row_demo-onsite-1` 1건, 2매 입금 대기, 0/3 |
| 모의 증빙 열기 | 위 행 안의 `DepositCheckCard` 액션 → `onsite_transfer_review` | 합성 증빙임을 표시, 입금 자동 확인 없음, 0/3 |
| 검토 취소 | `onsite_cancel_review` | 대기 상태, 0/3 |
| 모의 입금 확인 | 검토 다시 열기 → `onsite_confirm_deposit` | `onsite_outcome_confirmed`, 아직 미입장, 0/5 |
| 이름 검색 | `onsite_lookup` → `entry_search` | 검색어 현장 합성 관객, `entry_search_booking_demo-onsite-1`, 0/5 |
| 개별 티켓 선택 | 위 검색 행의 상세/입장 액션 → `entry_result` | 선택만으로는 0/5 |
| 1매 입장 | `entry_confirm` → `entry_complete` | 1/5, 최초 입장 시각 기록 |
| 잔여 확인 | `entry_next_scan` | 같은 검색 행 잔여 1명. 남은 매수는 별도 선택 후 입장 |
| 같은 단위 재시도 | 부모 테스트에서 선택 객체/티켓 ID를 그대로 재사용 | 중복, 1/5 유지. 검색의 새 선택은 다른 미사용 단위이므로 별개 |
| 신규 접수 마감 | 현장 목록 `entry_dev_cases_toggle` → `onsite_close_sales` | `onsite_open_sheet` 비활성, 기존 확인 행과 `onsite_lookup` 유지 |
| 검토 중 회수 | 검토 `entry_dev_cases_toggle` → `onsite_revoke_review` | `onsite_denied`, 가명/검토 상세 제거, 과거 확인 콜백 무효 |
| 검토 중 취소 | 새 라우트에서 접수/검토 → DEV 패널 → `onsite_cancel_application` | 검토와 취소 행 제거, 0/3, 과거 확인 콜백 무효 |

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
