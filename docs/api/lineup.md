# 라인업과 셋리스트 (JECT-165)

공연에 참여한 팀원은 공연 정보 탭의 **라인업 보기**에서 팀 카드를 길게 눌러 공연 순서를 바꿀 수 있다. 저장 후 서버 목록을 다시 읽는다. 팀 카드를 눌러 전체 셋리스트를 읽고, 서버가 편집을 허용한 내 팀에서는 검색한 곡과 직접 입력한 자작곡을 저장할 수 있다. [서버 PR #61](https://github.com/JECT-Study/highfive-5th-Server/pull/61) · [곡 검색 서버 PR #79](https://github.com/JECT-Study/highfive-5th-Server/pull/79) · [셋리스트 서버 PR #84](https://github.com/JECT-Study/highfive-5th-Server/pull/84) · [개발 서버 Swagger](https://dev-api.highfive-app.link/swagger-ui/index.html)

| 작업 | 계약 | 앱 동작 |
| --- | --- | --- |
| 라인업 조회 | `GET /api/v1/concerts/{concertId}/lineup` → `teams`, `emptySlotCount` | 서버 순서로 그린다. `lineupOrder`는 1부터이며 순서 미정이면 null이다. `setlistPreview`는 앞 3곡, `setlistTotalCount`는 전체 곡 수다. |
| 공연 순서 저장 | 같은 경로 `PUT {"bandIds":[7,3,12]}` → `data: {}` | 주최 팀도 옮길 수 있다. **현재 참여 중인 밴드 전부**를 한 번씩 보낸다. `409 CONCERT_014`이면 팀 구성이 바뀐 것이므로 다시 조회한다. |
| 팀 셋리스트 조회 | `GET /api/v1/concerts/{concertId}/teams/{bandId}/setlist` → `isHost`, `canEdit`, `band`, `songs` | 서버의 `canEdit`이 참이면 편집할 수 있다. 다른 팀의 카드와 종료 공연은 읽기 전용이다. `isHost`는 권한 값이 아니다. |
| 팀 셋리스트 저장 | 같은 경로 `PUT {"songs":[...]}` → `data: {}` | 완료할 때만 전체 목록을 최대 50곡까지 보낸다. 빈 목록은 모든 곡 삭제, 같은 곡을 두 번 넣는 것도 허용한다. 저장용 곡에는 `externalUrl`이 없다. |
| 곡 검색 | `GET /api/v1/songs?keyword=oasis` → `songs` | 로그인 후 제목·아티스트로 검색한다. 검색창은 앞뒤 공백을 빼고 서버 기준인 UTF-16 50단위 안에서 요청한다. 공백뿐이면 요청하지 않는다. 응답은 관련도순 최대 10곡이며 결과가 없으면 빈 배열, 앨범 이미지가 없으면 `albumImageUrl: null`이다. `503 CONCERT_013`이면 직접 입력으로 이어갈 수 있다. |

라인업 카드와 순서 편집 화면은 `teams[].band.genres`의 순서를 유지한다. 각 밴드의 `ETC` 자리에는 같은 `band`의 `genreCustomName`에서 앞뒤 공백을 뺀 이름을 표시한다. 이름이 누락되거나 null·공백이면 `기타`로 표시한다.

검색 곡(`SEARCHED`)은 `trackId`, `songTitle`, `artist`, `durationSeconds`와 선택적인 `albumImageUrl`을 보낸다. 직접 입력한 자작곡(`ORIGINAL`)은 제목과 선택적인 아티스트·길이를 보낸다. 제목 50자, 아티스트 30자까지이며 이모지와 줄바꿈을 허용하지 않는다. 검색 곡의 제목·아티스트는 각각 최대 100자, 길이를 입력하면 1초 이상이다. 검색 곡의 재생 주소는 조회 응답 전용이다.

### 직접 입력

합성 공연의 셋리스트에서 **곡 추가 → 직접 입력한 곡 추가**를 열면 검색어가 곡 제목에 남는다. 제목은 50자, 아티스트는 선택 입력으로 30자까지 받는다. 자작곡을 선택하면 아티스트 칸에 현재 밴드의 이름을 표시한다. 선택을 풀면 원래 입력한 아티스트를 복원한다. 길이는 생략하거나 분·초로 입력한다. 초는 0~59이고 입력한 길이는 총 1초 이상이어야 한다. **추가**는 현재 편집 목록에 넣고, **완료**를 눌러야 그 합성 공연에 저장한다. [곡 직접 입력 시안](https://www.figma.com/design/OQPKg0ar0MPA6GXYKMomWW/?node-id=2613-41)

음원 ID가 없는 직접 입력 일반 곡은 합성 저장소에서만 제목·아티스트·길이를 보존한다. 실서버 연동에는 이 곡을 저장할 계약이 추가로 필요하다. 자작곡은 기존 `ORIGINAL` 형식을 사용한다.

### 연결 경계

- 공연 상세는 `AppRoutes.showLineupOf(concertId)`로 연다. 실제 공연의 라인업 카드와 팀 셋리스트 주소는 서버 데이터를 연다. `--flavor dev --dart-define=MOCK_CONCERT=true`에서도 지정한 합성 공연만 메모리 저장소와 예시 곡 검색을 사용한다. 공연 모델이나 다른 기능의 화면을 import하지 않는다.
- 저장 중 권한이 바뀌거나 공연이 종료되면 권한을 다시 조회한다. 저장 응답이 유실되면 같은 목록을 다시 보내기 전에 서버 상태를 다시 불러온다.
- 새 팀은 합류 시 서버가 라인업 끝에 붙인다. 밴드 불러오기 화면이 팀 가입·제외 요청을 대신하지 않는다.
- 관객용 티켓 신청 페이지는 별도 웹 기능이다. 위 GET 두 개는 **참여 팀 멤버 전용**이므로 관객 페이지에서 호출하면 안 된다. 공개 페이지의 셋리스트 노출은 해당 공개 조회 계약과 연결해야 한다. 이 PR은 공개 API나 쓰기 권한을 추정하지 않는다.
