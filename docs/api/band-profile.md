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

## 백엔드에 확인할 것

1. **장르·연주 기간·지역·포지션을 표시 이름으로 줄 수 있는지.** "직접입력"(최대 10자) 값은 코드가 없어서,
   코드로 주면 앱이 직접입력 값과 코드 값을 따로 다뤄야 한다. 코드로 준다면 직접입력 값의 필드 이름을 정해야 한다.
2. **`isMyBand`·`inviteCode`를 서버가 판단해 주는지.** 앱은 팀원 목록으로 권한을 추정하지 않는다.
3. **사진·영상·공연·팀원·SNS를 한 응답에 담을지**, 목록마다 따로 조회할지.
4. 영상은 파일 없이 링크만 등록한다(기능명세서 6 비고). 썸네일을 서버가 만들어 줄지.
5. 오류 code. 아래 표는 제안이다.

## 오류 (제안)

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 404 | (미정) | 밴드 없음 (해체·잘못된 주소) | 안내 후 이전 화면으로 |
| 그 외 | - | 네트워크·서버 오류 | 실패 안내와 다시 시도 버튼 |

## 임시 구현과 교체

- API가 생길 때까지 DI에 `FakeBandProfileRepository`를 등록한다. dev flavor는 샘플 밴드를 보이고, prod는 빈 결과(찾을 수 없음)를 보인다.
- 실제 API가 배포되면 Service가 응답 `data`를 DTO로 읽고 Repository가 `BandProfile`로 바꾸는 구현을 추가한 뒤 DI 한 줄을 교체한다.
- 합류 코드 공유(코드 공유하기)는 이 응답의 `inviteCode`를 OS 공유 시트로 보낸다. 별도 API는 쓰지 않는다.
