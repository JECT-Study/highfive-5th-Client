# JECT-162 티켓 신청 일시중지·재개·마감

## 범위와 현재 단계

실제 검증된 JECT-161 `b93b075641c9ac48aab4f18bcf6068c0e6498dd3` 위에서 구현·최종 QA·R3 검토를 마친 로컬 인계 단계다. 사용자 직접 UI 확인은 미확인이다.

원격 티켓 API가 없으므로 합성 공연의 앱 메모리 상태만 다룬다. 진짜 신청·입금·관객 기록·공유 링크를 만들거나 변경하지 않는다. dev 진입은 기존 workspace를 재사용하고 새 라우트를 만들지 않는다.

## 요구와 선택 이유

`TicketSalesRepository`는 공연별 open/paused/closed를 보관한다. 주최자와 합성 공연을 명령 경계에서 검사한다. pause는 open에서만, resume은 paused에서만 적용한다. closed는 같은 페이지에서 되돌리지 않는다.

신청 기한과 공연 시작 중 빠른 시각을 cutoff로 쓴다. ViewModel 타이머는 그 시각에 표시를 갱신하며 저장소는 모든 조회·명령에서 시각을 다시 검사한다. 앱이 멈추거나 시스템 시계가 바뀌어 타이머가 늦어져도 늦은 재개 명령으로 마감 상태가 풀리지 않게 한다. lifecycle resumed에도 다시 읽는다. 이는 로컬 시계 기반 미리보기이며 서버의 최종 권한·마감 보장이 아니다.

`TicketSalesScope`는 `(actor, source: TicketScheduleSource)`를 묶는다. 저장 일정을 복사해 계속 신뢰하면 actor 전환 후 오래된 확인창이 이전 주최자 권한으로 명령할 수 있다. 따라서 실제 설정 저장소의 읽기 lease를 설정창 진입과 ViewModel 명령에서 다시 읽는다. 폐기된 lease의 denied만 처리하며 다른 설정 오류는 숨기지 않는다.

확인창을 여는 동안 같은 화면의 명령 버튼은 비활성화한다. 확인 뒤에는 mounted/scope를 검사하고 ViewModel이 일정 source와 권한을 다시 확인한다. 마감의 320px 확인 버튼은 짧은 `마감`을 사용한다.

확인창은 feature의 가장 가까운 Navigator에 연결한다. 루트 Navigator에 띄우면 actor 전환으로 내부 경로를 교체해도 이전 확인창만 남을 수 있다. `_showScopedDialog`는 `useRootNavigator: false`로 기존 공통 `AppDialog`를 재사용하며 공통 위젯은 바꾸지 않는다. 열린 마감·다시 만들기 확인창에서 actor를 전환하면 화면과 확인창이 함께 폐기되어야 한다.

열린 판매 확인창 중 cutoff에 도달하면 `ref.listen`이 closed 전이를 받아 현재 소유한 dialog만 취소한다. 저장소 상태는 이미 closed이며 확인창의 오래된 재개 안내도 남기지 않는다. dialog 결과를 처리하기 전에 route 참조를 해제하므로 확인 후 명령이 closed로 바뀌어도 부모 페이지를 잘못 pop하지 않는다. 이미 closed에서 여는 비변경 미리보기는 이 전이가 없어 그대로 안내만 표시한다.

## 마감 후 다시 만들기

Figma `2216:135843`은 별도 확인창이다. 현재 J159 페이지 계약에는 페이지 세대 교체나 활성 페이지 교환이 없고, J160 설정은 최초 저장 결과를 유지한다. 새 페이지와 링크를 실제로 만들었다고 표현하지 않는다.

대신 `다시 만들기 미리보기`로 비변경 확인창에 들어간다. 안내와 확인 버튼 어디에서도 생성·재개 명령을 호출하지 않는다. 확인·취소 후 같은 페이지의 closed를 유지한다. 이는 신규 세대 생성 기능을 구현한 것이 아니다.

## 코드 읽기 순서

1. 최종 `ticket_preview_workspace.dart`의 생성 후 builder가 저장된 source를 전달하는지 본다. 구형 evidence workspace.patch의 `_settings` 접근을 그대로 적용하지 않는다.
2. `ticket_sales_section.dart`의 `_change`에서 확인창 진입 전 `canManage`와 반환 후 scope 검사를 본다.
3. `ticket_sales_view_model.dart`의 `_schedule`, `_read`, `change`에서 폐기된 source와 타이머를 본다.
4. `ticket_sales_repository.dart`의 `read`, `change`, `cutoff`에서 actor와 terminal 전이를 본다.
5. 미러 경로의 repository/view_model/section/flow/entry 테스트를 본다.

## 직접 확인과 장애 순서

dev의 기존 생성 버튼에서 설정을 저장한 뒤 판매 관리에 진입한다. 일시중지 취소는 open을 유지하고 확인은 paused가 되어야 한다. 재개는 open으로 돌아가며 마감 확인은 closed가 되어야 한다. 마감 후 미리보기 확인창을 확인해도 생성 버튼이나 판매 재개 버튼이 생기면 안 된다.

actor를 바꾼 직후 이전 버튼을 놓거나 열린 확인창을 확인해도 이전 주최자의 저장 결과가 바뀌면 안 된다. source가 실제 경로 lease인지, 현재 actor와 같은 scope인지부터 확인한다. 다음은 cutoff와 주입된 clock, ViewModel 타이머/lifecycle, 마지막은 widget 재진입과 저장소 수명을 확인한다.

검증은 기존 lock inode를 유지하는 heavy.py와 FVM을 사용한다. 최종 소스와 검증 복사본의 동일성, 전체 format/analyze/import/tests/codegen 및 생성 파일 차이를 기록한 뒤 로컬 커밋한다. 위젯 PNG는 evidence에만 저장한다.

## 중간 검증 출처

- `integration-qa.log`: 실제 선행 위 ticketing 124개, 전체 analyze·import 검사 성공.
- `regression-red.log`: 판매 관리 합성을 ASCII에서만 제거했을 때 실제 진입 테스트가 해당 위젯 부재로 실패했다. 실제 소스와 바이트 단위로 원복했다.
- `codex-review-1.md`: P1/P2 없이 APPROVE. P3인 역할 전환 후 루트 확인창 잔존도 수정 대상으로 채택했다.
- `overlay-regression-red.log`: 실제 마감·다시 만들기 확인창이 전환 후 남는 두 경로를 수정 전에 재현했다.
- `final-qa.log`는 P3 수정 전 앱 테스트 375개까지 통과한 중간 실행이며 codegen 전에 중단했다. 최종 완료 증거로 사용하지 않는다.
- P3 이후 영향 UI와 최종 전체 게이트는 각각 `overlay-regression-green.log`, `final-fix-qa.log`로 구분한다.
- R2도 APPROVE이며 역할 전환 확인창 문제 해결을 확인했다. 추가 P3인 자동 마감 중 열린 안내는 `deadline-regression-red.log`의 두 경로에서 재현했고, `deadline-regression-green.log`에서 영향 UI 9개·전체 analyze가 통과했다. 멤버 전환 후에는 생성 완료 영역 아래 실제 AppNotice도 검사한다.
- 마지막 R3 검토와 최신 전체 게이트는 `codex-review-3.md`, `final-complete-qa.log`로 기록하며 네 번째 검토는 하지 않는다.

## 최종 결과와 남은 경계

R3는 APPROVE이며 P1/P2 지적이 없다. 최신 전체 게이트는 format 258개 변경 0, analyze 무결점, import 159개 OK, 앱 테스트 379개 통과, build_runner 0 outputs와 생성 파일·의존성 차이 없음, `FINAL_GATES_PASS`/exit 0이다. 최종 위젯 캡처는 evidence의 `final/` 19개이며 실제 기기·서버·사용자 직접 UI 확인과 구분한다.

R3가 낮은 우선순위로 남긴 첫 dialog 프레임 전 cutoff 경계는 직접 실행하지 않았다. route가 아직 할당되기 전에 마감되면 확인창이 뒤늦게 보일 가능성이 있다. 저장소는 명령마다 마감을 다시 검사하므로 closed는 유지된다. 이미 표시된 두 확인창의 자동 마감과 actor 전환 폐기는 실제 회귀로 검증했다. 이 경계를 해결했다고 주장하지 않으며 PR 본문에도 남긴다.
