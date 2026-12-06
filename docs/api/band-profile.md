# JECT-186 밴드 프로필 조회 계약

출처: dev Swagger `GET /api/v1/bands/{bandId}`(밴드 프로필 조회)·`GET /api/v1/users/me/bands`(내 밴드 목록)·
`GET /api/v1/codes` (2026-12-03 확인). 화면은 기능명세서 6과 Figma `내 밴드`(2216:137727, 팀원 없음 2216:137806)·
`밴드 프로필`(2217:124048)을 따른다.

## 읽는 순서

`app/di.dart`의 `setupDi` → `RemoteBandProfileRepository`
→ `BandProfileService`(프로필·내 밴드·시·군·구) + `BandRepository.fetchOptions()`(장르·포지션·연주 기간·시·도 표시 이름).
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
| (없음) | `concerts` | 빈 목록 → `우리 밴드 공연` 섹션 숨김 |
| `memberCount`·`myRole`·`positionCodes`(밴드 편성) | 안 씀 | 아래 "PR에 적을 것" |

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

1. **`우리 밴드 공연`(`concerts`) 필드가 없다.** 섹션은 남겨 두고 빈 목록이면 숨긴다. 백엔드가 추가하면 DTO·변환만 더한다.
2. **SNS 링크에 표시 글자가 없다.** Figma는 `@아이디` 칩이라 앱이 주소에서 만든다(위 규칙).
3. **영상 썸네일이 없다.** 영상 칸은 재생 아이콘만 보인다.
4. **헤더 `팀원 N명`은 실제 합류 인원(`members` 수)이다.** 응답의 `memberCount`(만들 때 입력한 수)는 쓰지 않는다. 기획 확인 필요.
5. 밴드 편성(`positionCodes`·`positionCustomName`)과 `myRole`은 이 화면 Figma에 자리가 없어 화면에 쓰지 않는다.
6. 팀원 닉네임이 null(프로필 만들기 전)이면 `알 수 없음`으로 보인다. 문구 기획 확인 필요.
