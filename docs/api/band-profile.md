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

## 밴드 신고 (서버 미지원)

다른 팀 프로필(서버가 `isMyBand: false`로 준, 다 읽은 프로필)에만 상단 ⋮가 있고 `신고하기` → 사유 시트(Figma `다른밴드프로필-신고하기`)를 연다. 읽는 중·다시 읽는 중·오류·없는 밴드·다른 `bandId` 응답·내 밴드면 ⋮가 없고, 프로필을 새로 받으면(계정 전환 등) 열린 시트와 입력을 버린다. 사유 5개(욕설 또는 비방, 성적인 발언이나 괴롭힘, 협박 또는 위협, 계좌이체 요구 혹은 외부 링크로 유도, 기타) 중 하나를 고르고 고른 줄 아래에 문자 200자까지 적는다. 기타만 보이는 글자가 필수다. 서버 신고 API는 채팅방(`POST /api/v1/chat-rooms/{roomId}/reports`)뿐이라 앱은 아무것도 보내거나 저장하지 않고, 채팅방 신고로 대체하지도 않는다. 시트는 제출 전부터 "밴드 신고 기능을 준비 중이에요. 입력한 내용은 전송되지 않아요."를 보이고, 제출을 눌러도 닫지 않고 이 안내를 강조한다. 이 안내는 시안에 없는 요소라 디자인 확인이 필요하다. 서버가 밴드 신고를 열면 사유 코드·글자 한도·중복 전송 방지·성공 안내를 정한다.

## 프로필 수정 (JECT-187)

내 밴드 프로필의 **프로필 수정하기** → `/bands/:bandId/edit` (Figma `밴드프로필-수정` 1372:21851, 기능명세서 50).
속한 팀원이면 대표자·팀원 누구나 고칠 수 있다. 권한은 서버가 최종 판단한다.

### 읽기

수정 화면 값은 따로 받지 않고 위 `GET /api/v1/bands/{bandId}` 응답의 **코드**를 그대로 쓴다 (`BandProfileDto.toForm()` → `BandProfileForm`).
`isMyBand`가 false이거나 `BAND_004`면 "수정할 수 없음" 화면이다. 고른 시·도의 시·군·구 칩은 `GET /api/v1/codes?types=DISTRICT&region=`로 받는다.

### 저장

```
PUT /api/v1/bands/{bandId}
Authorization: Bearer {accessToken}
```

```json
{
  "name": "새벽 세시",
  "genreCodes": ["ROCK", "ETC"],
  "genreCustomName": "시티팝",
  "positionCodes": ["VOCAL", "DRUM"],
  "positionCustomName": null,
  "careerLevel": "Y1_TO_3",
  "regionCode": "SEOUL",
  "districtCodes": ["11440"],
  "introduction": "홍대 밴드",
  "profileImageUrl": "https://…/band-profile/a.jpg",
  "snsLinks": ["https://instagram.com/dawn3"],
  "photos": ["https://…/band-photo/1.jpg"],
  "videos": ["https://youtu.be/x"]
}
```

- **통째로 바꾼다.** SNS·영상·사진을 각 입력 섹션에서 편집하고 각각 `snsLinks`·`videos`·`photos`로 순서대로 보낸다. 기존 영상의 쿼리 문자열도 유지하며, 빈 목록은 전부 삭제한다.
- 검증은 밴드 만들기와 같다 (이름 1~20자, 장르·포지션 1개 이상, 직접입력 1~10자, 시·군·구 1개 이상, 소개 1~200자). 서버 `BandUpdateRequest`(BE db88811)는 SNS 3개·사진 10장·영상 5개이며 링크는 각각 500자 이하, host가 있는 http(s)만 허용한다. 앞뒤 공백을 제거한 뒤 내부 공백·Unicode 구분 문자·제어 문자가 있으면 저장을 막고 입력칸에 오류를 보인다.
- 직접입력 값은 그 코드(`ETC`·`CUSTOM`)를 골랐을 때만 보낸다. 글자는 앞뒤 공백을 빼고, 빈 SNS·영상 줄은 뺀다. 빈 줄 추가만으로는 변경으로 보지 않는다.
- 새 사용자 제공 시안은 `SNS 링크 (선택)` → `영상 링크 (선택)` → `사진 (선택)` 순서다. 링크 행 높이는 47, 행 간격은 8이고 사진 셀은 66×66, 간격 8이다. 영상 안내는 공개 영상 링크를 붙여 넣으며 비공개 영상은 다른 사람이 볼 수 없음을 알린다.
- 응답은 바뀐 프로필(조회와 같은 형태)이지만 앱은 쓰지 않고 `bandMembersRevisionProvider`를 올려 프로필·내 밴드 목록·공연 만들기의 주최 밴드를 다시 읽게 한다 (화면을 먼저 닫아도).

### 사진

`POST /api/v1/uploads/presigned-url`로 주소를 받아 올린 뒤 `fileUrl`을 넣는다 (docs/api/profile.md).

| 칸 | `purpose` | 언제 올리나 |
| --- | --- | --- |
| 맨 위 "사진 변경하기" (대표 사진) | `BAND_PROFILE` | 수정 완료를 누를 때 |
| `사진 (선택)` 칸의 + (최대 10장) | `BAND_PHOTO` | 수정 완료를 누를 때, 칸 순서대로 |

업로드가 하나라도 실패하면 저장하지 않는다(입력은 그대로). 다시 누르면 이미 올린 사진은 또 올리지 않는다. 10MB를 넘거나 jpg·png·heic가 아니면 고르는 순간 안내한다.
밴드 만들기 사진 화면도 같은 방식으로 `BAND_PROFILE`을 쓴다 (docs/api/band-create.md).

### 오류

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 404 | `BAND_004` | 없는 밴드·삭제된 밴드 | "수정할 수 없어요" 안내 후 닫기 |
| 403 | `AUTH_005` | 이 밴드의 팀원이 아님 | 위와 같다 |
| 400 | `COMMON_004` | 필드 누락·형식·없는 코드·링크 개수 | `invalidInput` → "입력한 정보를 다시 확인해 주세요." |
| - | - | 연결 실패 | `network` → 안내, 다시 누를 수 있다 |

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

### JECT-187 (프로필 수정)

- SNS 최대 **3개**, 영상 최대 **5개**, 밴드 이름 **20자**는 새 사용자 제공 시안과 서버 계약을 따른다. 연주 기간 칩은 서버 코드 3개, 이름 중복 확인 API는 없어 별도 버튼을 두지 않는다.
- 영상은 새 사용자 제공 시안에 따라 독립된 `영상 링크 (선택)` 입력칸에서 추가·수정·삭제한다. SNS·사진과 독립된 제한과 저장 순서를 유지한다.
- 링크 삭제 "되돌리기" 토스트(예전 시안 2216:137215)는 새 시안에 없어 넣지 않았다.
- 대표 사진 지우기(기본 이미지로 되돌리기)는 시안에 없어 넣지 않았다. 바꾸기만 된다.
- 고친 것이 있는데 뒤로 가면 묻지 않고 닫는다 (시안에 확인 팝업이 없다).
- 팀원 공지: `app/router.dart`(bandEditRoute), `bandMembersRevisionProvider` 설명, `BandFailureReason`에 `photoRejected`·`photoUploadFailed` 추가, `UploadPurpose`에 `bandProfile`·`bandPhoto` 추가.
