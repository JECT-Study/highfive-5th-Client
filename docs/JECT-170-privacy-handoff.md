# JECT-170 개인정보 수명과 후속 인계

구현 범위는 합성 메모리 fixture다. 티켓 API 명세가 없으므로 엔드포인트,
wire DTO, 실제 관객·은행·계좌·전화번호 입력을 만들지 않는다.
환불 상세의 유일한 값은 송금 불가능한 `fixture:refund:void`다.

## 통합 기준

- J160 `TicketSchedule`의 공연 종료를 수명 기준으로 사용한다. 판매 마감이나
  공연 시작을 개인정보 폐기 시점으로 대신 사용하지 않는다.
- J163 `LocalTicketAccountOwnerRepository.resolveActor`에서 그 공연의 현재
  지정 주인을 다시 확인한다. 주최자 역할이나 과거에 받은 actor는 증명이 아니다.
- J166-169의 명단 저장소가 관객 데이터의 유일한 소유자다. 별도 privacy
  명단이나 사본 저장소를 만들지 않는다.
- 취소 명단 전체에 환불 정보를 싣지 않는다. 환불 대상의 명시적 상세 열기만
  허용하며, 역할 변경·상세 닫기·공연 변경·공연 종료에 열린 핸들을 잊는다. 접근 핸들은 자신이
발급받은 상세만 닫으며, 거부된 열기나 이전 방문의 늦은 정리는 현재 상세를
닫지 않는다.
- 공연 종료에 fixture 원본 식별 필드를 제거하고 반환한 명단, 검색 결과,
  입금자 projection, 지연 조회, 입장 인계의 재열람을 닫는다.

종료 값은 J160 `TicketSchedule.performanceEndsAt`이며 저장된 일정의 소유자는
`TicketPreviewSession`의 `TicketSettingsStore`다. 첫 저장 이벤트에서 종료
타이머를 시작하므로 그 뒤에 명단을 읽거나 화면에 남아 있을 필요가 없다. 행위자별 편집 lease를
수명 시계로 재사용하지 않고 같은 저장값을 읽는다. 재개 이벤트도 현재 방문의
실제 명단 저장소에 전달한다. 일정이 없으면 조회를 거부한다. 일정 저장 전
프리뷰를 방문했다는 이유로 원본을 폐기하지 않는다. 한 번 종료돼 폐기한
fixture는 종료 시각을 미래로 바꿔도 다시 생성하지 않는다.

환불 대상 판정은 J168 `ticketReversalFor`의
`TicketReversalAction.recordRefund`를 그대로 사용한다. 현재 지정 주인,
같은 공연, `cancelled` + `refundRequired`, 입장 인원 0 조건이 모두 필요하다.
이 열람 동작은 환불 완료 기록이나 실제 송금을 실행하지 않는다.

## JECT-171-175에 넘길 계약

| 작업 | 허용되는 연결 | 넘기지 않는 것 |
| --- | --- | --- |
| J171 QR 입장 | 같은 명단 저장소의 현재 scope로 다시 조회한 가려진 표시·수량·남은 인원·밴드·상태 | 환불 상세, 실제 QR credential, 입장 쓰기 구현 |
| J172 이름 검색 | 같은 저장소의 권한·종료 검사를 통과한 현재 projection만 검색 | 원본 이름·전체 전화, 종료 전 검색 결과의 재사용 |
| J173 입장 현황 | J169와 같은 명단의 비식별 수량 집계 | 관객별 식별 필드, 별도 roster cache |
| J174 현장 신청 | J160 일정·J163 최신 권한과 같은 명단 경계를 재사용 | 새 관객 입력, 실제 이체·PG, 환불 계좌 |
| J175 홈 운영 카드 | 일정과 비식별 집계만 표시하고 명단 접근은 현재 scope에서 재검사 | 개인정보를 넣은 라우트·홈 cache·신청 QR payload |

현재 방문이 없는 런타임 조회·입금·복원·환불 provider는 원본 fallback 없이
거부 핸들을 반환한다. 공유 원본 자체도 실제 방문 token/scope가 없으면
조회·명령을 거부한다. 원본과 각 접근은 방문 세대를 고정해 같은 행위자의
재방문으로 이전 행·명령·만료 예외의 집계가 되살아나지 않게 한다.
원본 발급에는 현재 방문 검사가 필요하며, 실제 세션은 바인딩된 Route를
사용한다. 단위 fixture는 합성 방문을 명시한다. 경로 pop뿐 아니라 교체·
제거 직후의 `Route.isActive`도 검사하며, 이전 권한에서 만든 버튼·확인창은
보관한 행의 수명을 다시 검사한다. 성공·예외 응답 모두 await 뒤에 시각과
권한을 재검사하므로 과거 전체 집계가 오류 객체로 우회 전달되지 않는다.
루트 저장소의 만료 오류도 집계를 스냅샷으로 저장하지 않고 읽는 시점의
담당·팀 범위로 계산한다. 상세의 중복 열기는 막고, 늦은 닫기는 그 열기의
토큰에만 적용한다. 상세를 연 행이 검색에서 해제되더라도 Dialog 완료의
finally에서 포착한 토큰을 반납한다. 본문 뒤로 가기는 Dialog 수가 아닌 본문 Route를 따른다.

후속 작업은 종료나 권한 변경 이벤트에서 선택·검색어·열린 상세를 버리고
지연 응답을 배제해야 한다. 종료된 fixture의 재시작·재개방으로 식별 정보를
복구하지 않는다. 입장 mutation과 중복 입장 방지는 각 후속 작업에서 별도로
정의하고 검증한다.

`TicketRosterRepository.load(scope)`는 후속 읽기의 경계다. 반환된
`TicketApplicant` projection을 별도 DTO나 JSON으로 복사해 보관하지 않는다.
J169 비식별 팀별 입금액·입장 인원 합계는 종료 직전의 확정/입장 행에서
보존한다. 종료 화면에는 이 집계와 종료 안내만 남는다. 종료 후에도 현재
담당자·주최자는 전체, 참여자는 소속 팀 합계만 읽으며 외부인에게는 숨긴다.
식별 행을 보관해서 집계를 재계산하지 않는다.

원본 합성 식별 표기의 소유자는 `FixtureTicketRosterRepository._identities`이며,
명단의 수량·상태 행에는 식별 문자열을 보관하지 않는다. 반환된 projection에는
원본 삭제 메서드가 없다. 공개 상태 복사 메서드도 같은 읽기 수명을
유지하며, 회수된 projection을 복사해서 집계 권한을 다시 만들지 않는다. 종료 타이머와 매 접근·resume 검사에서 식별 map과
명단을 비우며, 입금·복원마다 과거 행을 연결해 보관하지 않는다.
기존 projection도 `isReadable == false`가 되고 이름·접미사·입금자 표기를
돌려주지 않아야 한다. `TicketRosterQuery.matches`는 읽을 수 없는 행을
빈 검색어에서도 매칭하지 않는다. 수량·금액·합성 opaque ID가 남아 있다고
그 행을 입장 가능한 인계로 간주하면 안 된다.

J167의 실제 읽기 전용 인계는
`FixtureTicketRosterRepository.loadEntryPreview(scope)` →
`TicketEntryPreview.fromApplicant`다. J170 통합에서는 await 뒤에 종료·scope를
다시 검사하고, 이미 반환된 preview도 원본 projection의 수명에 따라
`qrEligible == false`, `remainingCount == 0`이 되게 한다.
이 값은 작동 QR이나 입장 허가가 아니다.

J168의 실제 상태 읽기는 `readReversalState(scope)`, 변경은
`reverse(scope, applicationId, action)`이며 J167 입금 변경은
`confirmDeposit`/`confirmDeposits`다. 모두 같은 `_applicants`를 사용한다.
종료에는 식별 필드와 목록뿐 아니라 fixture의 `_cancellationOutbox`도 비운다.
늦게 반환되는 reversal/entry 읽기는 종료된 식별 projection을 다시 만들지 않는다.

J171·J172의 명령은 보관한 projection의 상태만 신뢰하지 않고 그 시점의
저장소 경계에서 권한·종료·남은 인원을 재판정해야 한다. J170에는 QR 스캔,
입장 변경, 서버 트랜잭션이나 QR credential의 계약이 없다.

## 보장하지 않는 것

메모리 참조 제거는 Dart heap의 보안 소거, 스크린샷·클립보드 회수,
사용자가 이미 본 문자열의 회수를 뜻하지 않는다. 서버 권한·서버 파기,
백업·로그·분석 도구의 삭제, 다른 기기의 동기화도 검증하지 않는다.
실제 서버 통합 전에는 서버 권한 검사, 종료 시 파기 정책, 캐시·검색 인덱스와
지연 응답의 처리 계약이 필요하다. fixture 검증 통과를 운영 개인정보 보장의
증거로 사용하지 않는다.

## 확인과 장애 조사

검증은 실제 J169 선행 커밋이 반영된 J170 트리에서 다시 실행한다.
J166 임시 복사본의 결과는 통합 완료 근거가 아니다.
관련 테스트는 `test/features/ticketing/data/repositories/ticket_privacy_test.dart`와
`test/features/ticketing/models/ticket_refund_detail_test.dart`다. 첫 저장 타이머는
`ticket_privacy_schedule_test.dart`, 부모/원본/만료 예외의 방문 수명은
`ticket_privacy_visit_test.dart`, 실제 역할·경로·복사·이전 콜백·중복 열기·
본문 뒤로 가기는 `ticket_privacy_flow_test.dart`와
`ticket_privacy_lifecycle_test.dart`에서도 검증한다.
최종 QA의 실행 결과·기반 커밋·로그 경로는 한글 PR 본문에 별도로 기록한다.

확인 순서는 저장된 `performanceEndsAt` → 최신 `resolveActor` →
원본 명단의 폐기 → projection의 `isReadable` → 검색·화면 갱신이다.
직접 확인할 때는 합성 프리뷰에서 현재 지정 주인으로 환불 대상의 상세를
명시적으로 열고, 담당자를 바꾸면 다시 노출되지 않는지 본다.
주최자이지만 담당자가 아닌 경우, 다른 공연, 환불 완료·입금 확인 대기 건,
입장한 신청 건에서는 상세가 열리지 않아야 한다.
종료 직전 보관한 검색 결과와 열린 상세도 종료 후 내용을 반환하면 안 된다.

타이머 단위 검증은 Flutter 테스트의 가상 시간을 진행시킨다.
앱을 켜놓고 실제 종료 시각까지 기다리는 검증은 하지 않는다.
이 자동 검증과 사용자의 직접 UI 확인·운영 준비 여부는 별개다.
