# 공연 정보에서 서버 라인업 보기

공연에 참여한 계정은 정보 탭에서 참여 팀·공연 순서·곡 미리보기와 남은 자리를 본다. 팀별 전체 셋리스트는 [라인업 명세](../../api/lineup.md)의 조회 계약을 사용한다. [참여 팀 응답](../../api/concert-participants.md)

팀이 확정돼도 공연 순서는 아직 비어 있을 수 있다. 서버가 보낸 순서를 유지하고 순서 값이 비어 있으면 ‘미정’으로 표시한다. 빈자리도 서버가 계산한 값을 쓴다. 삭제된 팀이 응답에서 제외되는 경우 모집 목표에서 보이는 팀 수를 빼는 방식과 달라질 수 있다. [라인업 DTO](../../../apps/mobile/lib/features/lineup/data/dto/lineup_dto.dart)

## 직접 확인

1. 정보 탭에는 **라인업 보기**와 **공연 삭제** 버튼이 없어야 한다. 참여 밴드와 라인업에서 서로 다른 실제 팀을 눌러 공연 ID와 팀 ID가 맞는 셋리스트가 열리는지 확인한다. 정보 탭에서 연 셋리스트는 뒤로 가면 같은 정보 탭으로 돌아와야 한다. 셋리스트 주소로 직접 열었을 때의 복귀는 2번 라인업 경로를 따른다. 빈자리와 빼기(마이너스)는 팀 선택과 구분하고, 참여 밴드 편집 상태에서는 팀을 눌러도 셋리스트로 가지 않는지 확인한다.
2. 별도 `/shows/:showId/lineup` 직접 진입·설정 경로는 유지한다. 팀별 순서·곡 미리보기·남은 자리 수를 라인업 응답과 비교한다. 순서를 바꾼 뒤 다시 열어 확인하고, 편집 중 참가 팀이 바뀌면 최신 목록을 읽는다. 이 경로에서 연 셋리스트를 닫으면 라인업으로 돌아온다.
3. 주최 대표자의 공연 삭제는 원격 공연의 정보 수정 화면 **수정 완료** 아래 **공연 삭제하기**에서만 시작한다. 참여 밴드의 빼기는 해당 팀의 참여만 해제한다. 취소·주최 팀 제외 금지·중복·권한 상실·종료 공연의 읽기 전용을 [관리 권한 확인 순서](../../api/concert-permissions.md#직접-확인과-장애-추적)와 함께 확인한다.
4. 명시적으로 켠 개발 목업의 예약 공연 `990100`에는 공연 삭제 진입점이 없다. 참여 밴드에서 다른 팀을 빼는 동작은 현재 세션의 목록에서만 숨긴다. 서버형 삭제·빼기는 실제 세션 저장소와 테스트용 HTTP 응답을 쓰는 자동 테스트로 확인한다. 계정을 전환하면 새 계정의 권한과 응답을 기준으로 확인하고 이전 세션의 결과가 섞이지 않아야 한다.

문제가 생기면 요청한 공연·팀 ID, 상세의 권한·상태, 셋리스트의 `canEdit`, 계정 전환 시점, 쓰기 성공 후 조회 갱신 순으로 확인한다. 실제 로그인 계정의 개발 서버 데이터와 사용자 직접 확인은 별도다.

## 현재 동선 확인

`ConcertDetailView`에서 선택한 밴드가 `SetlistView`에 전달되는지 확인한다. 셋리스트에서 밴드 프로필을 열고 닫으면 셋리스트로 돌아와야 한다. `ConcertEditView`의 공연 삭제와 `ConcertParticipantRemoveButton`의 팀 빼기는 서로 다른 명령이다.

현재 확인할 소스는 `apps/mobile/lib/app/router.dart`, `features/performances/presentation/widgets/concert_info_tab.dart`, `concert_participants_preview.dart`, `concert_setlist_preview.dart`, `features/performances/presentation/views/concert_edit_view.dart`다. `features/` 경로는 `apps/mobile/lib/` 기준이다.

관련 자동 검증 경로는 다음과 같다. 이 문서 수정 작업에서는 테스트를 실행하지 않았다.

- [상세 진입](../../../apps/mobile/test/app/concert_show_route_test.dart)과 [셋리스트 왕복](../../../apps/mobile/test/app/lineup_navigation_test.dart)
- [정보 수정](../../../apps/mobile/test/app/concert_edit_route_test.dart)과 [참여 밴드 빼기](../../../apps/mobile/test/app/concert_band_removal_route_test.dart)
- [세션 저장소의 원격형 삭제](../../../apps/mobile/test/features/performances/data/repositories/session_concert_management_repository_test.dart)
- [라인업 직접 진입](../../../apps/mobile/test/app/lineup_routes_test.dart)과 [세션별 명단 격리](../../../apps/mobile/test/app/session_lineup_visibility_test.dart)
