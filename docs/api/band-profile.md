# JECT-186 밴드 프로필 조회 계약

출처: dev Swagger `GET /api/v1/bands/{bandId}`(밴드 프로필 조회)·`GET /api/v1/users/me/bands`(내 밴드 목록)·
`GET /api/v1/codes` (2026-12-03 확인), `GET /api/v1/bands/{bandId}/concerts`(밴드 공연 목록, 2026-12-09 확인). 화면은 기능명세서 6과 Figma `내 밴드`(2216:137727, 팀원 없음 2216:137806)·
`밴드 프로필`(2217:124048)을 따른다.

## 읽는 순서

`app/di.dart`의 `setupDi` → `RemoteBandProfileRepository`
→ `BandProfileService`(프로필·밴드 공연·내 밴드·시·군·구) + `BandRepository.fetchOptions()`(장르·포지션·연주 기간·시·도 표시 이름).
화면은 `features/bands/presentation/providers/band_profile_providers.dart`의
`bandProfileProvider(int bandId)`·`myBandsProvider`를 쓴다. 테스트는 `FakeBandProfileRepository`를 끼운다.

## 프로필 조회

```
GET /api/v1/bands/{bandId}
Authorization: Bearer {accessToken}
```

로그인한 회원이면 누구나 볼 수 있다(모집 공고·참여 팀 정보에서도 연다). 팀원 여부와 방 코드 노출은 서버가 판단한다.

```json
{
  "status": 200,
  "code": "COMMON_000",
  "data": {
    "bandId": 3,
    "name": "새벽세시",
    "genreCodes": ["ROCK", "ETC"],
    "genreCustomName": "시티팝",
    "positionCodes": ["VOCAL", "DRUM"],
    "positionCustomName": null,
    "careerLevel": "Y1_TO_3",
    "memberCount": 4,
    "regionCode": "SEOUL",
    "districtCodes": ["11440"],
    "introduction": "홍대에서 활동하는 4인조 락 밴드예요.",
    "profileImageUrl": null,
    "snsLinks": ["https://instagram.com/dawn3"],
    "photos": ["https://.../1.jpg"],
    "videos": ["https://youtu.be/..."],
    "members": [
      {
        "userId": 7,
        "nickname": "김민지",
        "profileImageUrl": null,
        "role": "LEADER",
        "positionCodes": ["VOCAL"],
        "positionCustomName": null
      }
    ],
    "isMyBand": true,
    "myRole": "LEADER",
    "inviteCode": "K7QX"
  }
}
```

### 읽는 값

| 응답 필드 | `BandProfile` | 바꾸는 규칙 |
| --- | --- | --- |
| `bandId`·`name`·`profileImageUrl` | 같은 이름 | 그대로 |
| `genreCodes`·`genreCustomName` | `genres` | 코드 → `GENRE` 이름. `ETC`는 직접 입력 값(비면 `기타`). 모르는 코드는 뺀다 |
| `careerLevel` | `careerLevel` | `CAREER_LEVEL` 이름 + ` 연주` (예: `1~3년 연주`). 모르면 숨김 |
| `regionCode`·`districtCodes` | `region` | `서울` / `서울 마포구, 서대문구` / `ALL`이면 `서울 전체` |
| `introduction` | `intro` | 앞뒤 공백 제거, null이면 빈 글자(섹션 숨김) |
| `photos`·`videos` | `media` | 사진 다음 영상, 서버 순서. 영상 썸네일 없음 |
| `members[]` | `members` | `role == LEADER` → 대표자 배지, 포지션은 장르와 같은 규칙(`CUSTOM`), `nickname` null → `알 수 없음` |
| `snsLinks` | `snsLinks` | 칩 글자를 주소에서 만든다(아래) |
| `isMyBand`·`inviteCode` | 같은 이름 | 그대로. 앱은 팀원 목록으로 권한을 추정하지 않는다 |
| (공연 목록 API) | `concerts` | 아래 "밴드 공연 목록". 빈 목록 → `우리 밴드 공연` 섹션 숨김 |
| `myRole` | `BandProfile.amLeader` (`LEADER`일 때만 true) | 대표자만 팀원 ⋯ 메뉴를 본다 (JECT-208) |
| `memberCount`·`positionCodes`(밴드 편성) | 안 씀 | 아래 "PR에 적을 것" |

SNS 칩 글자: `instagram.com/아이디`·`x.com/아이디`·`twitter.com/아이디` → `@아이디`,
첫 경로가 `@`로 시작하면(유튜브·틱톡·스레드) 그대로, 그 밖은 도메인(`www.` 제외), 주소가 아니면 받은 글자.

### 표시 이름

- 장르·포지션·연주 기간·시·도: `GET /api/v1/codes?types=GENRE,POSITION,CAREER_LEVEL,REGION`.
  밴드 만들기와 같은 `BandRepository.fetchOptions()`가 앱 실행 중 한 번 받는다.
- 시·군·구: `GET /api/v1/codes?types=DISTRICT&region={regionCode}`. 시·도마다 앱 실행 중 한 번 받는다.
  `ALL`만 있으면 부르지 않는다.

### 오류

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 404 | `BAND_004` | 없는 밴드·삭제된 밴드 | `null` → "찾을 수 없음" 화면 |
| 400 | `COMMON_004` | bandId가 숫자가 아님 | 라우터가 숫자만 넘겨 안 온다. 오면 `unknown` |
| - | - | 연결 실패 | `BandFailure.network` → 안내와 다시 시도 |
| 그 외 | - | 서버 오류 | `BandFailure.unknown` → 안내와 다시 시도 |

선택지·시·군·구 조회가 실패해도 같은 `BandFailure`로 화면 전체가 다시 시도 상태가 된다.

## 밴드 공연 목록

```
GET /api/v1/bands/{bandId}/concerts
Authorization: Bearer {accessToken}
```

`fetchProfile`이 프로필 조회와 **동시에** 부르고 결과를 `BandProfile.concerts`에 담는다. 로그인한 회원이면 누구나 볼 수 있다.
서버가 이 밴드가 주최·참여 중인 끝나지 않은 공연만, 가까운 날짜 순(미정은 맨 뒤)으로 준다. 앱은 순서를 바꾸지 않는다.

| 응답 필드 | `BandConcert` | 바꾸는 규칙 |
| --- | --- | --- |
| `concertId`·`title`·`posterImageUrl`·`region`·`isHost`·`teamCount` | 같은 이름 | 그대로 |
| `performDate`·`startTime` | 같은 이름 | 문자열 그대로. null(미정)이면 카드에 `날짜 미정`, 시간 숨김. D-day는 앱이 계산 |
| `status` | `ticketStatus` | `SELLING` → `티켓 판매 중`, `PREPARING` → `티켓 전`, 그 밖(`ENDED`·새 값) → 태그 없음 (내 공연 목록과 같다) |

오류: 둘 중 하나라도 `BAND_004`면 `null`(찾을 수 없음), 그 밖의 실패는 프로필 조회와 같은 `BandFailure`로 화면 전체가 다시 시도 상태가 된다.
위임·내보내기 응답에는 공연이 없지만 화면은 그 뒤 프로필을 다시 읽으므로 그대로 보인다.

## 팀원 관리 (JECT-208)

내 밴드 프로필에서 대표자가 팀원 ⋯ → 시트(Figma 1439:11648) → 확인 팝업(위임 1439:11867, 내보내기 1477:7499) 순서로 쓴다. 문구는 Figma를 따른다.

| 요청 | 하는 일 | 응답 |
| --- | --- | --- |
| `PUT /api/v1/bands/{bandId}/leader` body `{ "userId": 7 }` | 대표자를 넘긴다. 나는 팀원이 되고 되돌릴 수 없다. 주최 대표자·채팅 입력 권한도 넘어간다 | 바뀐 밴드 프로필 (조회와 같은 형태) |
| `DELETE /api/v1/bands/{bandId}/members/{memberUserId}` | 팀원을 밴드와 참여 중인 공연에서 뺀다. 다시 들어오려면 방 코드로 합류 | 바뀐 밴드 프로필 |

오류: `AUTH_005`(대표자 아님, 403), `BAND_004`(없는 밴드, 404), `BAND_005`(이 밴드 팀원 아님, 404), `BAND_006`(자기 자신, 400), `COMMON_004`(userId 누락).

앱 처리:
- 한 번에 하나만 보낸다. 처리 중에는 ⋯를 막는다.
- 성공하거나 서버가 거절하면(`network` 말고 모두) 프로필·마이페이지 내 밴드를 다시 읽어 서버 상태를 보인다. 공연 만들기의 주최 밴드 목록도 다시 받는다. 연결 실패면 바뀐 게 없으니 그대로 두고 안내만 한다.
- 화면을 닫은 사이 끝나도 다시 읽기는 한다 (`bandMembersRevisionProvider`).

## 내 밴드 목록

마이페이지 `내 활동` 탭의 `내 밴드`(Figma 2216:138534)가 쓴다. 칸을 누르면 위 프로필 조회로 간다.

```
GET /api/v1/users/me/bands
Authorization: Bearer {accessToken}
```

```json
{
  "data": {
    "bands": [
      { "bandId": 3, "name": "새벽세시", "profileImageUrl": null, "role": "LEADER", "inviteCode": "K7QX" }
    ]
  }
}
```

`bandId`·`name`·`profileImageUrl`만 `MyBand`로 읽는다. 합류한 순서이고, 속한 밴드가 없으면 빈 배열(섹션 숨김)이다.
오류: `USER_005`(사용자 없음) → `BandFailure.userNotFound`, 그 밖은 위와 같다.

## PR에 적을 것

1. ~~`우리 밴드 공연`(`concerts`) 필드가 없다.~~ 2026-12-09 `GET /api/v1/bands/{bandId}/concerts`로 연결했다 (위 "밴드 공연 목록").
2. **SNS 링크에 표시 글자가 없다.** Figma는 `@아이디` 칩이라 앱이 주소에서 만든다(위 규칙).
3. **영상 썸네일이 없다.** 영상 칸은 재생 아이콘만 보인다.
4. **헤더 `팀원 N명`은 실제 합류 인원(`members` 수)이다.** 응답의 `memberCount`(만들 때 입력한 수)는 쓰지 않는다. 기획 확인 필요.
5. 밴드 편성(`positionCodes`·`positionCustomName`)과 `myRole`은 이 화면 Figma에 자리가 없어 화면에 쓰지 않는다.
6. 팀원 닉네임이 null(프로필 만들기 전)이면 `알 수 없음`으로 보인다. 문구 기획 확인 필요.

### JECT-208 (팀원 관리)

- 시트·팝업은 공용 `showAppBottomSheet`·`AppMemberHeader`·`AppListRow`·`AppButton`·`AppDialog`(안내 띠)로 만들었다. `AppListRow`에 `destructive`(빨간 글자·아이콘)를 더했다.
- 시트의 포지션 태그는 `AppMemberHeader`가 태그 하나라 여러 포지션을 `, `로 이어 보인다.
- 명세의 "팀원이 없으면 메뉴 비활성 + 위임할 팀원이 없어요"는 ⋯가 대표자 아닌 줄에만 있어 팀원이 없으면 메뉴 자체가 없다. 대신 기존 "아직 함께하는 팀원이 없어요" 상자가 보인다.
- 새 대표자에게 가는 알림("○○밴드 대표자 권한을 위임받았어요")은 서버가 보낸다. 알림 목록·푸시 API가 아직 없다.
- 성공 토스트는 Figma에 없어 넣지 않았다 (대표자 배지가 옮겨 가고 목록이 바뀌는 것으로 보인다).

