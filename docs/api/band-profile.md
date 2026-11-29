# JECT-186 밴드 프로필 조회 계약 (제안)

출처: 없음. 2026-11-29 dev Swagger에 밴드 프로필 조회 API가 없다.
이 문서는 기능명세서 6과 Figma `내 밴드`(2216:137727, 팀원 없음 2216:137806)·`밴드 프로필`(2217:124048)에 맞춘
**앱 쪽 제안**이다. 백엔드와 합의하면 이 문서를 확정 계약으로 고친다.

## 읽는 순서

`app/di.dart`의 `setupDi` → `BandProfileRepository.fetchProfile(int bandId)`
→ `FakeBandProfileRepository`(API가 생길 때까지).
화면은 `features/bands/presentation/providers/band_profile_providers.dart`의 `bandProfileProvider(int bandId)`를 쓴다.

## 요청

```
GET /api/v1/bands/{bandId}
Authorization: Bearer {accessToken}
```

로그인한 사용자라면 누구나 볼 수 있다(다른 팀 열람 포함). 팀원 여부와 합류 코드 노출은 서버가 판단한다.

## 응답 예시

```json
{
  "data": {
    "bandId": 3,
    "name": "롹롹",
    "profileImageUrl": null,
    "genres": ["록", "인디"],
    "careerLevel": "1~3년 연주",
    "region": "서울 마포구",
    "intro": "홍대에서 활동하는 4인조 락 밴드예요.\n자작곡 위주로 공연하고 있어요.",
    "isMyBand": true,
    "inviteCode": "K7QX",
    "media": [
      { "type": "PHOTO", "url": "https://.../1.jpg", "thumbnailUrl": null },
      { "type": "VIDEO", "url": "https://youtu.be/...", "thumbnailUrl": "https://.../v.jpg" }
    ],
    "concerts": [
      {
        "concertId": 12,
        "title": "소음공장 합동공연",
        "posterImageUrl": null,
        "performDate": "2026-10-12",
        "startTime": "19:00",
        "region": "서울 마포구",
        "teamCount": 3,
        "isHost": true,
        "ticketStatus": "ON_SALE"
      }
    ],
    "members": [
      {
        "userId": 7,
        "nickname": "김민지",
        "profileImageUrl": null,
        "positions": ["보컬"],
        "isLeader": true
      }
    ],
    "snsLinks": [
      { "label": "@soeumgongjang", "url": "https://instagram.com/soeumgongjang" }
    ]
  }
}
```

## 읽는 값

| 응답 필드 | `BandProfile` | null |
| --- | --- | --- |
| `bandId` | `bandId` | 불가 |
| `name` | `name` | 불가 |
| `profileImageUrl` | `profileImageUrl` | 허용 |
| `genres[]` | `genres` | 불가 (빈 배열 가능) |
| `careerLevel` | `careerLevel` | 허용 |
| `region` | `region` | 허용 |
| `intro` | `intro` | 불가 (빈 문자열 가능) |
| `isMyBand` | `isMyBand` | 불가 |
| `inviteCode` | `inviteCode` | 팀원이 아니면 null |
| `media[]` | `media` (`PHOTO` → `BandPhoto`, `VIDEO` → `BandVideo`) | 불가 |
| `concerts[]` | `concerts` (`BandConcert`) | 불가 |
| `members[]` | `members` (`BandMember`) | 불가 |
| `snsLinks[]` | `snsLinks` (`BandSnsLink`) | 불가 |

`ticketStatus`는 `BEFORE_SALE`·`ON_SALE`·`CLOSED` 중 하나로 제안한다.

## 내 밴드 목록 (제안)

마이페이지 `내 활동` 탭의 `내 밴드`(Figma 2216:138534)가 쓴다. 칸을 누르면 위 프로필 조회로 간다.

```
GET /api/v1/users/me/bands
Authorization: Bearer {accessToken}
```

```json
{
  "data": [
    { "bandId": 3, "name": "새벽세시", "profileImageUrl": null },
    { "bandId": 4, "name": "롹롹", "profileImageUrl": null }
  ]
}
```

| 응답 필드 | `MyBand` | null |
| --- | --- | --- |
| `[].bandId` | `bandId` | 불가 |
| `[].name` | `name` | 불가 |
| `[].profileImageUrl` | `profileImageUrl` | 허용 |

속한 밴드가 없으면 빈 배열이다. `BandProfileRepository.fetchMyBands()`가 읽는다.

## 프로필 수정 (JECT-187, 제안)

기능명세서 50, Figma `밴드 프로필 수정`(2216:137061, 링크 삭제 되돌리기 2216:137215).
속한 팀원이면 누구나 수정한다. 권한은 서버가 최종 판단한다. 밴드 삭제·초대·팀원 내보내기는 이 범위가 아니다.

조회 응답은 표시 이름을 주지만 수정 화면의 칩은 `GET /api/v1/codes`의 코드로 고른다(docs/api/band-create.md).
그래서 수정 화면은 코드로 된 현재 값을 따로 받고, 같은 모양으로 다시 보낸다. 앱은 `BandProfileForm`으로 읽고 보낸다.

### 현재 값 `GET /api/v1/bands/{bandId}/form`

```json
{
  "data": {
    "name": "롹롹",
    "genreCodes": ["ROCK", "INDIE"],
    "genreCustomName": null,
    "positionCodes": ["VOCAL", "GUITAR", "CUSTOM"],
    "positionCustomName": "꽹과리",
    "careerLevel": "Y1_TO_3",
    "regionCode": "SEOUL",
    "introduction": "홍대에서 활동하는 4인조 락 밴드예요.",
    "profileImageUrl": null,
    "snsUrls": ["https://www.youtube.com/watch?v=bSs..."],
    "media": [
      { "type": "PHOTO", "url": "https://.../1.jpg", "thumbnailUrl": null },
      { "type": "VIDEO", "url": "https://youtu.be/...", "thumbnailUrl": "https://.../v.jpg" }
    ]
  }
}
```

조회(`GET /api/v1/bands/{bandId}`)가 위 코드 필드를 함께 준다면 이 요청은 없어도 된다.

### 저장 `PATCH /api/v1/bands/{bandId}`

Body는 위 `data`와 같은 필드를 모두 보낸다(바뀐 것만 보내지 않는다). 규칙은 밴드 생성과 같다.

| 필드 | 타입 | 필수 | 설명 |
| --- | --- | --- | --- |
| name | String | O | 1~10자, 한글·영문·숫자. 바꾸면 이름 확인을 먼저 한다 |
| genreCodes · genreCustomName | String[] · String | O · △ | 생성과 같다 |
| positionCodes · positionCustomName | String[] · String | O · △ | 생성과 같다 |
| careerLevel | String | O | `CAREER_LEVEL` 코드 |
| regionCode | String | O | `REGION` 코드 (시·도) |
| introduction | String | O (앱) | 1~200자 |
| profileImageUrl | String | X | 업로드한 `fileUrl`. 지우면 `null` (기본 이미지) |
| snsUrls | String[] | O | 0~5개, `http`·`https` 주소 |
| media | Object[] | O | 0~10개. `type`(`PHOTO`·`VIDEO`)과 `url` |

응답은 수정된 프로필(조회 응답의 `data`와 같은 모양)을 제안한다. 앱은 성공하면 프로필을 다시 읽는다.

### 수정 오류 (제안)

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 403 | (미정) | 팀원이 아님 (내보내졌거나 탈퇴) | 안내 후 프로필로 돌아감 |
| 404 | (미정) | 밴드 없음 | 안내 후 이전 화면으로 |
| 409 | BAND_001 | 저장 시점 이름 중복 | 이름 칸에 안내, 다시 확인 |
| 400 | COMMON_004 | 필수값 누락·형식 위반·없는 코드·개수 초과 | 입력 확인 안내 |
| 그 외 | - | 네트워크·서버 오류 | 입력을 지우지 않고 실패 안내 |

## 백엔드에 확인할 것

1. **장르·연주 기간·지역·포지션을 표시 이름으로 줄 수 있는지.** "직접입력"(최대 10자) 값은 코드가 없어서,
   코드로 주면 앱이 직접입력 값과 코드 값을 따로 다뤄야 한다. 코드로 준다면 직접입력 값의 필드 이름을 정해야 한다.
2. **`isMyBand`·`inviteCode`를 서버가 판단해 주는지.** 앱은 팀원 목록으로 권한을 추정하지 않는다.
3. **사진·영상·공연·팀원·SNS를 한 응답에 담을지**, 목록마다 따로 조회할지.
4. 영상은 파일 없이 링크만 등록한다(기능명세서 6 비고). 썸네일을 서버가 만들어 줄지.
5. 오류 code. 아래 표는 제안이다.
6. **(수정) 코드로 된 현재 값**을 조회 응답에 넣을지, `GET /bands/{bandId}/form`으로 따로 줄지.
7. **(수정) 이름 확인**(`GET /bands/name-availability`)이 자기 밴드의 현재 이름을 "사용 중"으로 답하는지.
   앱은 이름을 바꾸지 않으면 확인하지 않는다.
8. **(수정) 밴드 사진 업로드 `purpose`**. 생성과 같은 이유로 아직 없어 사진을 새로 올릴 수 없다
   (docs/api/band-create.md "확인 필요").
9. **(수정) SNS 칩 이름**(`@계정`)을 주소에서 서버가 만들어 줄지. 수정 화면은 주소만 받는다.
10. **(수정) 영상 링크 입력 위치.** Figma 수정 화면에는 사진 추가 칸만 있다. 영상 추가는 디자인 확인 전까지 넣지 않는다.

## 오류 (제안)

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 404 | (미정) | 밴드 없음 (해체·잘못된 주소) | 안내 후 이전 화면으로 |
| 그 외 | - | 네트워크·서버 오류 | 실패 안내와 다시 시도 버튼 |

## 임시 구현과 교체

- API가 생길 때까지 DI에 `FakeBandProfileRepository`를 등록한다. dev flavor는 샘플 밴드를 보이고, prod는 빈 결과(찾을 수 없음)를 보인다.
- 실제 API가 배포되면 Service가 응답 `data`를 DTO로 읽고 Repository가 `BandProfile`로 바꾸는 구현을 추가한 뒤 DI 한 줄을 교체한다.
- 합류 코드 공유(코드 공유하기)는 이 응답의 `inviteCode`를 OS 공유 시트로 보낸다. 별도 API는 쓰지 않는다.
