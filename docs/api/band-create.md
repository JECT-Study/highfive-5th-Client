# 밴드 만들기

`GET /api/v1/codes` · `GET /api/v1/bands/name-availability` · `POST /api/v1/bands`

- dev 서버: `https://dev-api.highfive-app.link` (Swagger `/swagger-ui/index.html`, 태그 "밴드")
- 기능명세서 4번 (JECT-184, 원본 JECT-71). 계약 기준은 2026-11-29 Swagger다. 기능명세서·Figma와 다르면 서버를 따른다 (아래 "확인 필요").
- dev DB는 개발 중 초기화될 수 있다.

BE 명세를 앱에서 쓰는 부분만 옮겼다. 명세가 바뀌면 이 파일과 밴드 DTO를 같이 고친다.

- 호출 시점: `nextStep`이 `BAND_START`일 때 온보딩 2/3 "새 밴드 만들기" → 밴드 정보 1·2 → 사진 화면 "다음"(사진 있음) 또는 "건너뛰기".
- 순서: 정보 화면이 열리면 코드 목록을 받는다 → 이름 "중복 확인" 통과, 나머지 필수값 입력 → 사진 화면에서 생성 → 방 코드 안내.

## 코드 목록 `GET /api/v1/codes?types=GENRE,POSITION,CAREER_LEVEL,REGION`

개인 프로필(docs/api/profile.md)과 같은 API다. 칩·목록에는 `name`을, 생성 요청에는 `code`를 쓴다. 앱은 코드를 하드코딩하지 않는다.

| 위치 | 이름 | 값 |
| --- | --- | --- |
| Header | Authorization | `Bearer {accessToken}` |
| Query | types | `GENRE,POSITION,CAREER_LEVEL,REGION` |

| type | 화면 | 비고 |
| --- | --- | --- |
| GENRE | 연주 장르 칩 (여러 개) | `ETC`를 고르면 입력칸 |
| POSITION | 연주 포지션 칩 (여러 개) | `CUSTOM`을 고르면 입력칸 |
| CAREER_LEVEL | 연주 기간 칩 (하나) | Swagger enum 기준 `UNDER_1Y` / `Y1_TO_3` / `OVER_3Y`. `ANY`는 모집 공고용이라 밴드에는 쓰지 않는다 |
| REGION | 활동 지역 (하나, 시·도) | |

## 밴드 이름 사용 가능 여부 `GET /api/v1/bands/name-availability`

"중복 확인" 버튼을 눌렀을 때만 부른다 (닉네임과 같은 방식). 형식 오류·중복도 에러가 아니라 200 + `available: false`다. 이름을 고치면 확인 결과를 지운다.

| 위치 | 이름 | 값 |
| --- | --- | --- |
| Header | Authorization | `Bearer {accessToken}` |
| Query | name | 확인할 밴드 이름 (URL 인코딩) |

### 응답 (200)

| 필드 | 타입 | Null | 설명 |
| --- | --- | --- | --- |
| available | Boolean | X | 사용 가능 여부 |
| reason | String | O | `INVALID_LENGTH` / `INVALID_CHARACTER` / `DUPLICATED`. 가능하면 `null` |

```json
{
  "status": 200,
  "code": "COMMON_000",
  "message": "요청이 성공했습니다.",
  "data": { "available": false, "reason": "DUPLICATED" }
}
```

서버 규칙: 1~10자, `^[가-힣a-zA-Z0-9]+$`, 살아 있는 밴드끼리만 비교, 영문 대소문자 구분.

### 에러

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 400 | COMMON_004 | `name` 파라미터 없음 | 개발 오류 |
| 401 | AUTH_002 | 액세스 토큰 만료 | 인터셉터가 재발급 후 다시 요청 |

확인 결과는 참고용이다. 생성 직전 다른 사람이 가져갈 수 있어 생성의 `BAND_001`이 최종 판단이다.

## 밴드 생성 `POST /api/v1/bands`

밴드를 만들고 요청한 회원을 대표자로 등록한 뒤 방 코드를 발급한다. 대표자 배정·방 코드 발급은 서버가 한다.

| 위치 | 이름 | 값 |
| --- | --- | --- |
| Header | Authorization | `Bearer {accessToken}` |
| Header | Content-Type | `application/json` |

### Body

| 필드 | 타입 | 필수 | 설명 |
| --- | --- | --- | --- |
| name | String | O | 1~10자, 한글·영문·숫자 |
| genreCodes | String[] | O | 1개 이상, 개수 제한 없음. `ETC`를 고르면 `genreCustomName` 필수 |
| genreCustomName | String | △ | 최대 10자. `ETC`가 없으면 `null` |
| positionCodes | String[] | O | 1개 이상, 개수 제한 없음. `CUSTOM`을 고르면 `positionCustomName` 필수 |
| positionCustomName | String | △ | 최대 10자. `CUSTOM`이 없으면 `null` |
| careerLevel | String | O | `CAREER_LEVEL` 코드 |
| memberCount | Integer | O | 1~20 |
| regionCode | String | O | `REGION` 코드 (시·도) |
| introduction | String | X | 최대 200자. 비우면 `null` |
| profileImageUrl | String | X | 업로드 URL 발급에서 받은 `fileUrl`. 건너뛰면 `null` (최대 500자) |

```json
{
  "name": "새벽세시",
  "genreCodes": ["ROCK", "ETC"],
  "genreCustomName": "시티팝",
  "positionCodes": ["VOCAL", "DRUM"],
  "positionCustomName": null,
  "careerLevel": "Y1_TO_3",
  "memberCount": 4,
  "regionCode": "SEOUL",
  "introduction": null,
  "profileImageUrl": null
}
```

### 응답 (201)

| 필드 | 타입 | Null | 설명 |
| --- | --- | --- | --- |
| bandId | Long | X | 만든 밴드 ID |
| name | String | X | 밴드 이름 |
| inviteCode | String | X | 방 코드 (영문 대문자+숫자 4자리). 복사·공유해 팀원을 초대한다 |

```json
{
  "status": 201,
  "code": "COMMON_000",
  "message": "요청이 성공했습니다.",
  "data": { "bandId": 12, "name": "새벽세시", "inviteCode": "K7QX" }
}
```

생성 뒤에는 속한 밴드가 생기므로 서버 규칙상 `nextStep`이 `HOME`이 된다 (docs/api/auth-login.md). 응답에 `nextStep`이 없어 앱이 저장된 값을 `HOME`으로 바꾼다.

### 에러

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 409 | BAND_001 | 생성 시점 이름 중복 | 밴드 정보 1 화면으로 돌아가 이름 다시 확인 |
| 400 | COMMON_004 | 필수값 누락, 형식 위반, 없는 코드, 직접 입력 값 누락·형식, 팀원 수 범위 (`errors[].field`·`reason`) | 필드별 안내 |
| 404 | USER_005 | 토큰의 회원이 없음 | 토큰 삭제 후 로그인 화면 |
| 401 | AUTH_002 | 액세스 토큰 만료 | 인터셉터가 재발급 후 다시 요청 |

## 확인 필요

- **밴드 사진 업로드 purpose 없음**: `POST /api/v1/uploads/presigned-url`의 `purpose`는 아직 `USER_PROFILE`뿐이다. BE: "온보딩에서는 `USER_PROFILE`만 사용, 밴드·포스터 용도는 해당 기능 개발 때 추가". 밴드용 값이 생기기 전까지 사진은 "건너뛰기"(`profileImageUrl: null`)만 저장된다. 업로드 URL 발급도 아직 가짜 응답이다 (docs/api/profile.md).
- **밴드 소개 필수 여부**: 기능명세서 4번은 필수, API는 선택(`null` 허용). 앱은 기능명세서를 따라 필수로 막는다 (1~200자). 서버도 필수로 맞출지 BE에 알린다.
- **연주 기간 "5년 이상"**: Figma에는 있고 서버 코드에는 없다. 앱은 서버 목록만 보여 준다.
- **활동 지역 구 단위**: Figma는 시·도 드롭다운 + 구 칩(서울 전체·마포구…), API는 시·도 하나(`regionCode`)만 받는다. 앱은 시·도만 고른다.
- **팀원 수 최소값**: API는 1~20, Figma는 2에서 "−"를 비활성으로 그렸다. 앱은 2에서 시작해 2~20만 고르게 한다.
- **Figma 포지션 칩 "드럼" 중복**: 시안 오타. 서버 목록을 쓰므로 앱에는 영향 없다.
