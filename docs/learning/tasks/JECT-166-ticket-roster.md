# JECT-166 티켓 신청 명단

2026-11-28. 구현을 명시적으로 요청받은 범위만 작성했다. 사용자 이해·직접 확인·운영 준비 완료를 의미하지 않는다.

## 범위와 선택

- 명단 조회, 초대 밴드/상태/현장 필터, 허용된 표기 검색만 제공한다.
- `TicketRosterView(scope: ...)`는 높이가 제한된 영역에 넣는다. 실제 `TicketManagementPreview`의 생성 완료 주최자/멤버 분기에는 `TicketRosterSection(scope: ...)`을 연결했다. 내부 세로 ListView 없이 기존 부모 스크롤을 공유하며 외부인 거절과 라우터는 바꾸지 않는다.
- Layout: 세로 `ListView` 하나가 필터·검색·신청 행을 스크롤한다. 필터 줄만 가로로 스크롤한다.
- 정보 우선순위는 상태/밴드 선택, 검색, 신청 정보다. JECT-167/168의 선택·입금·취소 명령은 없다.
- `DepositCheckCard`는 쓰기 버튼과 체크박스가 필수라 이번 조회 행에 직접 쓰지 않았다. 기존 공통 칩·입력·태그·버튼과 의미 토큰을 사용했다.

## 코드에서 확인할 경계

- `TicketRosterScope = TicketOwnerScope`, 즉 `({String concertId, String actorId})`. 역할은 호출자에게 받지 않는다.
- `TicketRosterRepository.load(scope)`는 `Future<List<TicketApplicant>>`, `changes`는 `Stream<String>`이다.
- `FixtureTicketRosterRepository(LocalTicketAccountOwnerRepository authority, {bool Function(TicketRosterScope)? isCurrent})`가 유일한 명단 원본인 private `_applicants`를 가진다. 후속 명령도 이 저장소를 확장한다. `isCurrent` 생략은 분리된 합성 조회에만 허용하며 실제 프리뷰는 현재 세션으로 제한한다.
- 매 조회마다 JECT-163의 `resolveActor`로 현재 권한을 확인한다. 고정 합성 공연 `demo-concert` 외에는 거절한다.
- 현재 계좌 주인에게만 합성 입금자 표기를 반환한다. 주최자에게도 별도 계좌 담당 지정이 없으면 입금자가 없다.
- 주최자/현재 계좌 담당자는 전체 명단, 나머지 합성 멤버 A/B는 해당 초대 밴드 명단만 받는다. 이 밴드 범위 정책은 서버 명세가 없는 보수적 로컬 가정이다.
- J163 다중 팀 계약 반영: `resolveActor`로 권한을 확인한 뒤 같은 저장소의 `read(scope).members`에서 현재 행위자의 `teams` 전체를 읽는다. 명시적 enum 매핑으로 A/B 팀을 합성 A/B 밴드에 연결한다. 멤버 A는 두 밴드, 멤버 B는 B 밴드에 접근한다. 표시용 `.team` 문자열이나 첫 팀으로 권한을 추론하지 않는다.
- 검색은 저장소가 반환한 `maskedLabel`과 nullable `depositorLabel`만 사용한다. 숨긴 원본 입금자에 대한 일치 건수·행·검색 결과를 만들지 않는다.
- 계좌 담당 변경 이벤트가 오면 VM은 기존 데이터를 비우고 재조회한다. 공연·행위자를 Provider family 키로 사용한다.
- `ticketRosterActorScopeProvider`는 기존 세션의 `ValueListenable<TicketPageScope>`를 받는다. 별도 역할·행위자 저장소를 만들지 않는다. 행위자 전환 알림 안에서 이전 데이터와 검색 상태를 동기로 폐기하므로 다음 프레임·Provider dispose를 기다리지 않는다.
- 스코프 입력은 `dependencies: []`, 저장소 Provider와 VM family는 사용하는 스코프 Provider를 `dependencies`에 명시한다. 실제 중첩 프리뷰 테스트에서 확인한 누락 의존성 오류를 수정한 결과다.
- 실제 164의 `ticketPreviewActorOverrides(session)`를 그대로 사용하고 166 소유 listenable 입력과 명단 VM factory만 추가한다. 부모에서 미리 구독한 명단 VM이 자식에 재사용되지 않도록 검사한다. 164의 Page/Owner/Sales/Actor 선언은 수정하지 않는다.
- 저장소 Provider는 자신을 만든 행위자 수명에 고정된다. 세션 알림 또는 Provider 종료가 오면 해당 핸들을 영구 무효화한다. host→member→host로 돌아와도 이전 저장소가 다시 허용되지 않는다. 현재 범위 검사는 세대 고정 권한 핸들을 호출하기 전에 수행한다.
- 최초 테스트에서 `AsyncNotifier`가 로딩 전환에도 이전 `.value`를 보존하는 것을 확인했다. `Notifier<AsyncValue<TicketRosterState>>`가 상태를 직접 소유하게 바꾸고, 조회 세대 번호로 늦은 이전 응답을 버린다. 실패한 보안 단언을 완화하지 않았다.
- 원본 이름·전화번호·계좌·QR·네트워크·영속 저장은 없다. 합성 표기는 `관객 01**`, `입금 01**`, 전화 접미사는 `9001` 같은 네 자리다.
- 행에는 `신청` 금액과 `입금 확인` 금액을 별도로 표시한다. 입금 대기 신청의 30,000원이 실제 확인 금액 0원과 혼동되지 않는다.

## 명세와 디자인 근거

Notion API 본문과 Swagger에는 티켓 엔드포인트가 없다. wire DTO/URI를 만들지 않았고 추정 필드는 코드의 `명세 없음` 주석으로 구분했다.

직접 읽은 PNG와 `figma-nodes.json`의 프레임:

- `2216:134754`: 입금 대기와 취소 요청 표시.
- `2216:134788`: 신청자 표기·전화 접미사·금액·수량·입금자·초대 밴드·신청 시각·채널.
- `2216:134898`: 현장 필터.
- `2216:134969`: 취소 필터와 환불 필요/입금 확인 필요/취소 완료 표시.

시안의 다크 밴드 스타일은 최종 팔레트가 아니라는 작업 계약에 따라 현재 워크트리의 공통 디자인 토큰을 썼다. 시안과 픽셀 일치 검증은 하지 않았다.

## 상태와 검증

| 상태 | 표시 | 다음 행동 | 표시하지 않는 것 |
| --- | --- | --- | --- |
| 조회 중/권한 변경 | 로딩 | 조회 완료 대기 | 이전 입금자·빈 명단 판정 |
| 권한 거절 | 권한 안내 | 다시 시도 | 검색 입력·명단 |
| 조회 실패 | 실패 안내 | 다시 시도 | 0건으로 위장한 결과 |
| 성공 | 허용 필드와 명단 | 필터·검색 | 원본/숨긴 입금자 |
| 검색 결과 없음 | 조건 변경 안내 | 검색어·필터 변경 | 숨긴 필드의 일치 건수 |

작성한 테스트는 5개 파일, 17개 사례다.

- `test/features/ticketing/data/repositories/fixture_ticket_roster_repository_test.dart`: 외부인/다른 공연 거절, 주최자 입금자 제한, 담당 교체/해제의 투영과 검색.
- `test/features/ticketing/models/ticket_roster_filter_test.dart`: 상태·채널·부분 입장과 밴드/검색 교집합.
- `test/features/ticketing/presentation/view_models/ticket_roster_view_model_test.dart`: 대기/실패, 계정별 상태 분리, 담당 변경 시 이전 데이터 폐기, A→B→A 전환 뒤 늦은 이전 A 응답 폐기.
- `test/features/ticketing/presentation/views/ticket_roster_view_test.dart`: 기존 스크롤 경계, 실제 검색·필터와 담당 해제 시 입력 초기화, 열린 밴드 선택지 갱신, scope 교체·캐시 재진입, 권한 없는 검색과 외부인 화면.
- `test/features/ticketing/presentation/views/ticket_management_roster_test.dart`: 실제 `TicketManagementPreview`에서 생성 완료 주최자/멤버 진입, 다음 프레임 전 이전 VM·저장소 핸들 거절, 검색 초기화, 멤버 밴드 범위·입금자 제거, 외부인 명단 제거.

테스트의 관찰 대상은 행 식별자·노출 필드·오류/대기 상태다. 권한 분기나 필터를 없애면 잘못된 행이 반환되어 실패하도록 작성했다. 기존 티켓 명단 테스트는 없었다. 테스트 전용 운영 API를 추가하지 않았다.

정적 파일 범위·후행 공백 검사를 실행했다. 이후 리드가 조기 테스트를 허용해 `/tmp/hf-ject166-LQKNME`에 실제 JECT-159–164의 기능 파일과 승인된 좁은 명단 진입점 패치를 조합했다. 제공된 `heavy.py` 배타 잠금으로 포맷, 대상 분석, 15개 테스트가 통과했다(exit 0, `mon_PNQ6C9D3YTEMF0W7`). 초기 실행에서 발견한 이전 상태 보존 결함과 실제 중첩 ProviderScope의 누락 의존성을 수정한 후의 결과다. 통과한 복사본의 포맷을 원래 166 소유 파일에만 패치로 반영했다.

실행 명령: `fvm dart format lib/features/ticketing test/features/ticketing`, `fvm flutter analyze --no-pub lib/features/ticketing test/features/ticketing`, `fvm flutter test --no-pub test/features/ticketing --reporter expanded`.

위 결과는 선행 파일을 조합한 과거 조기 검증이다. 이후 게시된 J164 PR #33의 실제 SHA `ea365c6d0b8f05386de23d841c4c4a597839b1a4`를 166이 상속했다. 메타데이터는 재적용하지 않았다. 과거 `/tmp/JECT-166-roster-mount.patch`는 이전 프리뷰용이므로 최종 패치로 사용하지 않는다. 실제 부모에서는 주최자/멤버 생성 완료 분기와 166 소유 스코프만 최소 수정했다. 후속 입금·취소 명령과 전역 라우터는 수정하지 않았다.

위 15개 통과는 J163 다중 팀 계약 반영 전 결과다. 이후 멤버 A의 A/B 전체 범위와 담당 해제 후 멤버 B의 B 전용 범위를 기존 저장소 테스트에 반영했다. 최신 실제 부모 검증은 아래 455개 전체 테스트 결과로 구분한다.

다중 팀 변경의 저장소·테스트 두 파일은 별도 ASCII 복사본에서 `heavy.py`를 통해 `fvm dart format`으로 구문·포맷을 확인했다. `mon_9878VJHWM4RXYHS6`: 2개 파일, 변경 없음, exit 0. 이는 분석이나 테스트 통과를 뜻하지 않는다.

실제 부모 검증 사본은 `/tmp/hf-JECT-166-final-dVYiCj`다. 첫 실행 `mon_QMHF5F2J8DFM7HXY`에서 전체 분석과 import 178개가 통과했고 명단 14/15개가 통과했다. 실패는 VM 테스트의 이전 단일 팀 4건 기대값으로, 새 A/B 공동 소속 8건과 입금자 비노출 단언으로 수정했다. 실제 프리뷰의 부모 VM 선구독·정상 watch 생성·paint 전 ABA·이전 저장소 거절·B 투영·외부인 거절은 이 실행에서 통과했다.

이후 실제 부모 위 전체 앱 테스트 455개가 통과했다. 변경 테스트 대상 분석, 코드 생성과 288개 파일 포맷 검사도 통과했다. 코드 생성 결과와 원본의 양방향 Dart 소스 비교는 차이 없음이다. 프로젝트의 기존 `--delete-conflicting-outputs` 옵션은 현재 생성기가 무시한다는 경고가 있으나 생성은 성공했다. SDK·의존성·기존 명령 문서는 바꾸지 않았다.

실제 `TicketManagementPreview`의 명단 있음·검색 결과·빈 검색·외부인 거절 PNG 4장을 430×932 logical px에서 캡처하고 직접 확인했다. Flutter 위젯 렌더와 합성 fixture의 증거이며 실기기·시뮬레이터·인증 서버 검증이 아니다. 첫 캡처 실행은 행 key가 wrapper와 Container에 중복 발견돼 두 사례가 실패했다. 하네스 locator만 실제 `TicketApplicantRow` 타입과 신청 ID로 한정한 뒤 해당 두 캡처만 재실행해 통과했다. 앱 소스나 455개 전체 테스트를 다시 실행하지 않았다.

로그·PNG·하네스·소스 비교 및 최종 커밋 연결 영수증은 `/Users/beomseok/dori-lanes/hf-ticket/evidence/JECT-166/`에 둔다. 코드 리뷰와 로컬 커밋 영수증은 최종 확정 단계에서 작성하며, 사용자 이해·직접 확인·실제 운영 준비를 대신 선언하지 않는다.

Codex R1의 두 조건부 지적은 실제 위젯에서 재현했다. 담당 해제 뒤 `EditableText`가 `입금 03`을 유지했고, 열린 시트에도 이전 3개 선택지가 남았다. 입력 컨트롤러를 초기 상태·scope 교체·VM 알림에 동기화하고 시트도 같은 scoped 명단 Provider를 구독하게 수정했다. 컨트롤러의 캐시된 다른 scope 전환 역시 `관객 04` 대신 `관객 03`을 보이는 실패를 확인한 뒤 초기화 수명을 보완했다. 기존 권한 저장소·조회 세대·J164 override는 바꾸지 않았다.

이 최종 수정 후 `final-r2-gates.log`에서 전체 앱 457개, 전체 분석, 288개 파일 포맷과 실제 프리뷰 캡처 6개가 통과했다(exit 0). 새 캡처는 담당 해제 후 빈 검색 표시와 B 전용 밴드 시트 상태를 포함한다. 이전 455개/4장 결과와 구분하며 최종 캡처·검증 소스 지문을 다시 기록한다.

문제 발생 시 저장소 `resolveActor`와 필드 투영 → `changes` 이벤트/VM 초기화 → 필터 교집합 → View 순서로 확인한다. 직접 UI 확인은 계좌 담당 지정 전후 `입금 03` 검색, 담당 교체 후 이전 담당자의 결과 제거, 상태/현장/밴드 조합 순으로 한다.
