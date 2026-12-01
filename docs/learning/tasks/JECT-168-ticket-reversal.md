# JECT-168 취소·복원·환불 기록

## 범위와 선택 이유

실제 J167 `578f25b522ec0c272c2e273b2d69853b929385d1` 위에 통합했다. 서버 명세가 없는 로컬 합성 흐름이며 실제 이체·환불·알림 전송·QR 발급·입장 인원 변경은 하지 않는다. 기존 FixtureTicketRosterRepository의 private 행 목록과 J163 현재 권한을 재사용한다.

TicketReversalAction과 ticketReversalFor가 확인 복원·취소 수락·외부 환불 완료 기록의 상태 전이를 정의한다. 저장소는 현재 actor, 같은 _visibleRows 가시성, 신청 현재 상태와 enteredCount를 검사한 뒤 await 없이 행과 합성 outbox를 함께 바꾼다. 소비 수량은 confirmed/entered 행에서 계산하므로 중복 수량 복구 카운터가 없다. 입금된 취소 요청을 재현하는 합성 행 11을 추가했으며 J167의 A 현장 09/B 온라인 12는 유지한다.

## 세대와 이벤트

TicketRosterAccess는 명령 시작 전에 방문·actor 세대를 검사하고, 효과 조회는 반환 직전에도 세대·권한 변경을 검사한다. 이미 반영한 명령의 성공은 이후 화면 전환으로 실패로 바꾸지 않는다. 이전 화면의 결과 표시는 VM의 세대 검사로 막는다. TicketManagementPreview는 같은 session.roster를 조회·입금·취소 provider에 주입한다. family factory와 dependencies를 명시하므로 부모에서 미리 읽은 VM을 상속하지 않는다.

TicketReversalActions는 렌더·확인창 열기·비동기 확인 반환 시 session generation과 scope를 검사한다. host→member→host 왕복에서도 이전 확인은 행·수량·outbox를 바꾸지 않는다. VM도 생성 당시 현재 세대인지 확인하고 중복 실행을 막는다.

성공한 명령은 rowChanges를 한 번 발생시켜 검색어·상태·팀 필터를 보존한 채 다시 읽는다. changes는 실제 권한 무효화용으로 유지하며, 권한/actor 변경 때 기존 투영과 검색을 동기적으로 비운다. 명령 실패나 중복 거절은 이벤트를 내지 않는다.

효과 조회는 행과 outbox를 같은 await 없는 구간에서 복사한 snapshot으로 계산한다. 조회 중 취소가 발생해도 취소 전 수량과 취소 후 알림을 섞지 않는다. 입금 확인 대상에서 빠진 신청은 체크 선택 집합에서도 제거하므로 대기로 복원됐을 때 이전 선택이 되살아나지 않는다.

## 검증과 한계

실행 결과와 정확한 커밋은 외부 인계의 pr-body.md, commit-receipt.json과 로그로 연결한다. 프로토타입의 58개 통과를 실제 부모 검증으로 사용하지 않는다. 사용자 이해·실기기 확인·운영 준비·게시 권한은 QA와 별개다.

독립 R1의 성공 응답 뒤 권한 거절·혼합 snapshot·체크 선택 복원은 실제 실패 세 개로 재현한 뒤 수정했다. 테스트/캡처는 고정 시계를 주입한다. root autoDispose VM은 listen으로 유지해 child 저장소 identity와 함께 비교한다. 각 명령의 허용 상태에서 enteredCount만 0/1로 대조하며, 확인창이 열리기 전 보관 콜백과 열린 확인창의 세대 왕복을 각각 검증한다.

문제가 생기면 현재 session generation/scope → authority.resolveActor와 _visibleRows → 원본 행 상태/enteredCount → rowChanges와 조회 VM → 확인창과 명령 VM 순서로 확인한다. 합성 상태는 상위 ProviderContainer가 살아 있는 동안만 유지되며 앱 재시작이나 서버 데이터와 연결되지 않는다.

직접 확인: dev의 /dev/ticket-page에서 샘플 대표를 선택하고 페이지/계좌 주인을 설정한다. 검색·상태·팀을 선택한 후 확인 복원을 실행하면 필터가 유지되고 대상 행이 현재 필터에서 사라진다. 실제 담당자 또는 역할을 바꾸면 검색과 이전 입금자 표기가 비워져야 한다. 신청 01의 취소 확인/닫기, 11의 취소 후 환불 필요, 06의 외부 환불 완료 기록, 05의 입장 후 취소 거절을 확인한다. 실제 입금/환불 실행으로 해석하지 않는다.
