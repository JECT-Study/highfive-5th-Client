# JECT-150 참여 밴드 조회 계약

2026년 12월 3일 개발 서버가 `GET /api/v1/concerts/{concertId}/lineup`을 제공합니다. [Notion 라인업 조회](https://app.notion.com/p/e5cf857a78dc82378a7381f95aa89d26) · [개발 서버 Swagger](https://dev-api.highfive-app.link/swagger-ui/index.html)

공연 페이지(`ConcertDetailView`)의 접근 확인과 정보 탭의 참여 밴드 미리보기(`ConcertParticipantsPreview`)가 이 계약을 쓴다.

## 읽는 순서

`app/di.dart`의 `setupDi` → `ConcertParticipantsRepository.fetchParticipants(int concertId)`
→ `RemoteConcertParticipantsRepository` → `ConcertDetailService.fetchParticipants` 순서로 읽는다.
화면은 `features/performances/presentation/providers/concert_participants_providers.dart`의
`concertParticipantsProvider(int concertId)`(`FutureProvider.autoDispose.family`)를 쓴다.
주최 대표자가 정보 탭의 밴드 편집에서 빼기를 확인하면 `DELETE /api/v1/concerts/{concertId}/teams/{bandId}`를 호출한다. 성공 후 공연 상세와 참여 밴드·라인업을 다시 읽는다. 서버는 합류 팀 수를 1 줄이고 다음 채팅방 조회부터 해당 팀을 제외한다. 커밋 후 빠진 밴드의 멤버(뺀 사람 제외)에게 서버가 비동기로 알림을 만든다. 전달이나 실시간 구독의 즉시 종료는 보장하지 않는다. [관리 권한과 거부 응답](./concert-permissions.md)

## 읽는 값

라인업 응답 `data.teams[]`(공연 순서대로)에서 참여 밴드 미리보기와 프로필에 필요한 값만 읽는다.
정보 탭은 서버 순서대로 팀별 곡 제목과 전체 곡 수를 표시한다. 같은 응답의 `emptySlotCount`는 팀 목록과 함께 `ConcertRoster`에 담는다. 2026-12-20 사용자 정정 기준으로 참여 밴드와 라인업의 실제 팀을 누르면 해당 공연·팀의 셋리스트로 바로 이동한다. 정보 탭에서 연 경우에만 뒤로 가면 같은 정보 탭으로 돌아온다. 셋리스트 주소로 직접 들어와 이전 화면이 없거나 앱이 그 팀의 셋리스트를 지원하지 않으면 라인업으로 간다. 주최 대표자가 참여 밴드 편집(빼기) 상태를 켜 두면 팀 선택으로 셋리스트에 가지 않는다. 별도 **라인업 보기** 버튼은 두지 않는다. 빼기 버튼과 빈자리는 셋리스트 이동 대상이 아니다. [현재 동선 확인](../learning/tasks/concert-live-lineup.md#현재-동선-확인)
라인업 구역은 [시안](https://www.figma.com/design/OQPKg0ar0MPA6GXYKMomWW/?node-id=2220-137235)처럼 시간축 옆에 카드를 쌓는다. 응답에 팀별 시각이 없어 모든 팀을 한 시점(미정) 아래에 둔다. 카드에는 받은 장르·인원·곡 수만 싣고 인원을 모르면 숨긴다.
빈 자리가 있으면 마지막에 합류 대기 줄을 두고, 주최 대표자에게만 그 아래 **팀 추가하기**를 보인다. 공고가 없으면 기존 공고 작성 흐름, 모집 중인 공고가 있으면 받은 문의로 연결한다. 종료·알 수 없는 공연, 마감·알 수 없는 공고, 연결된 경로가 없는 화면에서는 숨기고 합류 허용은 서버가 최종 판단한다.

| 응답 필드 | `ConcertParticipant` | null |
| --- | --- | --- |
| `teams[].band.bandId` | `bandId` (JSON 정수만) | 불가 |
| `teams[].band.name` | `name` | 불가 |
| `teams[].isHost` | `isHost` | 불가 |
| `teams[].band.profileImageUrl` | `profileImageUrl` | 허용 (응답 키는 필수) |
| `teams[].band.genres` | `genres` (불변 목록) | 불가 |
| `teams[].band.genreCustomName` | `genreCustomName` | 누락·null 허용 |
| `teams[].band.memberCount` | `memberCount` (JSON 정수만) | 불가 |
| `teams[].setlistPreview` | `setlistPreview` (앞 3곡의 제목) | 이전 응답에서 누락 가능 |
| `teams[].setlistTotalCount` | `setlistTotalCount` (전체 곡 수) | 이전 응답에서 누락되면 해당 팀의 요약을 숨김 |

필수 값이 없거나 null이면 파싱 실패다(사진 값의 null은 허용).
주최 여부를 false로 채우거나 소수 ID·인원을 정수로 자르지 않는다.
이전 최소 `ConcertParticipant` 생성자도 계속 쓸 수 있으며 모르는 인원은 null이다. DTO는 그 기본값으로 잘못된 wire 응답을 감추지 않는다.
`isHost`는 주최 팀 표시용이다. 관리 버튼은 공연 상세의 `myPermissions`(서버 판단)로 정한다.

정보 탭은 서버가 준 빈자리 수를 표시한다. 참여 상태가 유지된 채 밴드 자체가 삭제된 경우 서버는 해당 팀을 명단에서 숨겨도 합류 팀 수에 포함한다. 공연에서 빼기로 참여가 끝난 팀은 합류 팀 수에서도 빠진다. 빈자리 수를 제공하지 않는 기존 로컬 샘플에서는 모집 목표와 보이는 팀으로 계산한다.
요약에는 정확한 수를 보이고 빈자리 아바타는 최대 5개만 만든다.
실제로 모집 중인 공고와 공연에서만 모집 안내를 보인다.
공고가 없거나 마감·판매 단계면 남은 수는 빈자리로 표시한다.
밴드 프로필은 선택한 팀의 `ETC` 자리에 그 팀의 `genreCustomName`을 앞뒤 공백 없이 표시한다. 이름이 누락되거나 null·공백이면 `기타`로 표시한다.
참여 밴드 요약은 공연 상세와 라인업 응답으로 표시한다.
참여 밴드를 누르면 먼저 해당 팀의 셋리스트를 연다. 셋리스트의 밴드 프로필 보기에서는 `/shows/:showId/bands/:bandId`로 이동한다. 실제 공연의 프로필에서 `팀원 보기`를 누르면 공통 밴드 프로필이 `GET /api/v1/bands/{bandId}`로 팀원 명단을 조회한다.
셋리스트 위에 연 프로필을 닫으면 셋리스트로 돌아간다. 프로필 주소로 직접 들어와 이전 화면이 없으면 해당 공연 정보로 돌아간다. 개발용 합성 공연에서는 팀원 보기 버튼을 숨긴다.

## 오류

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 404 | CONCERT_001 | 공연 없음 (삭제 포함) | 상세·참여 밴드 중 어느 조회든 이 오류면 이전 내용을 숨기고 안내 후 이전 화면으로 보낸다 |
| 403 | AUTH_005 | 참여 팀 멤버가 아님 | 위와 같다 |

403·404는 자동 재시도하지 않는다. 화면은 위 HTTP·code 쌍만 접근 차단으로 분류한다.
다른 오류는 갱신 전 값이 있어도 실패와 다시 시도 버튼을 보인다. 수동 재시도 응답을 기다리는 동안에는 버튼을 다시 누를 수 없다.

## 개발용 공연

`--flavor dev --dart-define=MOCK_CONCERT=true`의 예약된 합성 공연 `990100`만 로그인 세션의 메모리에서 라인업을 조회한다. 주최 팀 대표가 다른 팀의 빼기 표시를 누르면 이 세션에서만 숨길지 묻는다. 다른 공연 ID와 기본 dev·prod 화면은 서버에서 조회·제외한다. 계정을 바꾸면 이전 세션의 늦은 응답은 폐기한다.

## 검증

`apps/mobile`에서 다음 테스트를 실행한다.

```sh
fvm flutter test --flavor dev test/features/performances/data test/app/concert_participants_di_test.dart
```

실제 계정으로 서버에서 참여 밴드를 조회하는 확인은 별도로 진행한다.
