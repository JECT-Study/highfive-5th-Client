# JECT-171 합성 입장 프리뷰

2026-11-28. 구현 범위는 이 워크트리의 dev 전용 프리뷰다. 부모 세션이 QA, 캡처, 커밋과 PR을 담당한다. Flutter/FVM, 테스트, 포맷, 분석, 빌드, 시뮬레이터 실행은 이 구현 세션에서 하지 않았다. 사용자 이해·직접 검증·운영 준비가 완료되었다고 판정하지 않는다.

## 구현 계약과 선택 이유

- `EntryDemoView` → `EntryViewModel` → `SyntheticEntryRepository`. 공유 `AppTopBar`, `AppButton`, `AppNotice`, `AppBottomSheet`, `QrListCard`와 기존 theme 토큰을 사용한다.
- `EntryScope`는 공연·합성 행위자·세대다. 조회와 입장 명령 모두 현재 범위와 입장 담당 권한을 다시 검사한다. 계정/공연을 바꿨다가 돌아와도 이전 세대의 결과로 입장할 수 없다. 입금 권한을 입장 권한으로 사용하지 않는다.
- **명세 없는 합성 가정:** 신청과 티켓 단위를 나눈다. `demo-booking-pair`의 `demo-unit-1`, `demo-unit-2`는 각각 1명을 소비한다. 동일 단위 재실행은 최초 시각을 그대로 돌려주며 다른 단위를 막지 않는다. 실제 QR payload나 다매권 서버 정책은 정의하지 않는다.
- 명령마다 최신 신청 상태·만료·사용 이력을 검사한다. `admit`은 시각을 한 번 받아 만료 검사와 사용 기록에 함께 쓰고, 검사와 기록 사이에 비동기 경계가 없다. 한 프로세스 메모리 원장에 대한 보장이며 서버/여러 단말의 원자성 보장이 아니다.
- 기본 시계는 `2026-11-28 09:30:00 UTC`. 저장소 생성자의 `clock`으로 교체한다. 실시간 서버 시각을 가장하지 않는다.
- 초기 현황은 `0/3`: 확인된 같은 신청 2매 + 만료 사례 1매. 입금 대기·취소·다른 공연은 분모에서 제외한다. 만료되었다고 입금 확인 사실이 사라지지는 않으며, 분모는 입장 가능 수와 다르다.
- 읽기/닫기는 기록하지 않는다. 허용된 확정만 기록한다. 거절 결과는 관객 정보를 노출하지 않고 권한이 없으면 현황도 `0`으로 대체하지 않는다.
- `activate`, `revokeOperator`, `cancelBooking`은 이 합성 원장 시나리오 제어용이다. 실제 계정 전환/취소 API가 아니다. 입장 후 취소/환불 정책은 구현하지 않는다.
- route에서 나가 마지막 구독이 정리되면 Provider와 원장을 폐기한다. 다시 진입하면 새 fixture다. 브라우저/앱 설정, URL, 로그, 분석 이벤트, 보안 저장소, 네트워크를 사용하지 않는다.

## 진입과 캡처 계약

dev에만 `AppRoutes.devEntry` (`/dev/entry`)를 등록한다. 로그인 전과 약관 동의 전에도 합성 프리뷰는 열리지만 일반 공연 경로의 세션 제한은 유지한다. prod에는 이 경로와 갤러리 링크가 등록되지 않는다.

앱에서 DEV 띠 길게 누르기 → dev 위젯 모음 → `entry_demo_link`. 프리뷰 내부는 세로 스크롤이다. 아래쪽 버튼은 `ensureVisible` 후 누른다. 카메라/스캔 가능한 QR 그림은 없다. 자동 캡처 도구는 구현하지 않았다.

키는 모두 명시적인 `ValueKey<String>`이다. 공유 버튼은 의미 있는 한글 라벨과 버튼 semantics를 제공한다.

| 흐름 | 조작 키 | 관찰 키 / 기대 결과 |
| --- | --- | --- |
| 대기 | 진입 | `entry_scan`, `entry_totals` = 0/3 |
| 첫 관객 결과 | `entry_case_guest_1` | `entry_result`, `entry_guest_details`, 잔여 2명 |
| 조회 취소 | `entry_close_result` | `entry_scan`, 여전히 0/3 |
| 첫 단위 확정 | `entry_case_guest_1` → `entry_confirm` | `entry_complete`, 잔여 1명, 현황 1/3, 최초 시각 09:30:00 UTC |
| 같은 단위 재스캔 | `entry_next_scan` → `entry_case_guest_1` | `entry_duplicate`, 최초 시각·잔여·현황 유지, 확정 버튼 없음 |
| 같은 신청 다른 단위 | `entry_next_scan` → `entry_case_guest_2` → `entry_confirm` | `entry_complete`, 잔여 0명, 현황 2/3 |
| 다른 공연 | 대기에서 `entry_case_wrong_concert` | `entry_wrong_concert`, 상세/확정 없음 |
| 미등록 | 대기에서 `entry_case_unknown` | `entry_unknown`, 상세/확정 없음 |
| 만료 | 대기에서 `entry_case_expired` | `entry_expired`, 상세/확정 없음 |
| 취소 | 대기에서 `entry_case_cancelled` | `entry_cancelled`, 상세/확정 없음 |
| 입금 대기 | 대기에서 `entry_case_unpaid` | `entry_unpaid`, 상세/확정 없음 |
| 권한 없음 | 대기에서 `entry_case_denied` | `entry_denied`, 상세/확정 없음, 현황 권한 안내 |
| 결과 뒤 권한 상실 | 새 프리뷰 → `entry_case_guest_1` → `entry_revoke_before_confirm` | 저장소의 확정 경로에서 거절 → `entry_denied`, 이전 관객 상세 제거 |
| 결과 이후 대기 복귀 | `entry_next_scan` | `entry_scan`; 권한 상실 상태는 화면 종료까지 유지 |
| 프리뷰 종료/초기화 | `entry_back` → 갤러리 링크로 재진입 | 새 원장, 현황 0/3 |

`entry_name_search`는 JECT-172 진입 자리의 비활성 버튼이다. JECT-171에는 이름 검색을 구현하지 않는다. 완료 화면은 캡처할 수 있도록 다음 스캔 버튼을 누를 때까지 유지한다.

## 부모 QA에 넘기는 테스트

- `test/features/entry/data/repositories/synthetic_entry_repository_test.dart`: 조회 무기록, 개별 단위 replay/최초 시각, 동일 신청의 별도 단위, 각 거절의 무기록, 조회 후 권한/취소/만료 변경, 공연/행위자 전환과 세대 폐기, 원장 종료.
- `test/features/entry/presentation/view_models/entry_view_model_test.dart`: 연속 선택·확정, 확정 시 최신 취소로 과거 상세 폐기, 구독 종료 뒤 새 원장.
- `test/features/entry/presentation/views/entry_demo_view_test.dart`: 실제 버튼 경유 조회/닫기/확정/중복/별도 단위, 각 거절 UI, 결과 뒤 권한 상실, 320 폭에서 스크롤로 확정 접근.
- `test/app/entry_router_test.dart`: dev guest/약관 전 직접 진입, 갤러리 링크, 일반 경로 보호, prod 미등록.

테스트는 작성했지만 실행하지 않았다. 편집기의 진단은 이 워크트리의 Flutter/Riverpod/package import를 해석하지 못해 연쇄 오류를 보고했다. 의존성 설정을 수정하거나 실행하지 않았다. 부모가 포맷·분석·import 검사·테스트를 수행해야 한다.

문제 발생 시 **scope/권한 → booking 상태·티켓 단위·clock → 원장 기록 → VM 결과 → route/provider 구독 수명** 순서로 확인한다. Figma 픽셀 일치, 접근성 런타임, 실제 기기, 실제 서버·QR·카메라·다중 단말 경합은 미검증이다.
