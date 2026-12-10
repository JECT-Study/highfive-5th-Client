# 밴드 만들기

`GET /api/v1/codes` · `POST /api/v1/bands`

- dev 서버: `https://dev-api.highfive-app.link` (Swagger `/swagger-ui/index.html`, 태그 "밴드")
- 기능명세서 4번 (JECT-184, 원본 JECT-71). 밴드명, 활동 지역 코드, 생성 요청 본문은 2026-12-05 개발 서버 Swagger 기준이다. 별도 언급이 없는 항목은 2026-11-29 연동 기록이다.
- dev DB는 개발 중 초기화될 수 있다.

BE 명세를 앱에서 쓰는 부분만 옮겼다. 명세가 바뀌면 이 파일과 밴드 DTO를 같이 고친다.

- 호출 시점: `nextStep`이 `BAND_START`일 때 온보딩 2/3 "새 밴드 만들기" → 밴드 정보 1·2 → 사진 화면 "다음"(사진 있음) 또는 "건너뛰기".
- 순서: 정보 화면이 열리면 코드 목록을 받는다 → 이름 형식과 나머지 필수 입력값 확인 → 사진 화면에서 생성 → 방 코드 안내.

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

### 시·도별 시·군·구 목록

시·도를 고르면 `GET /api/v1/codes?types=DISTRICT&region=SEOUL`처럼 선택한 시·도 코드를 `region`으로 보낸다. 응답의 `data.DISTRICT` 순서대로 각 항목의 `name`을 칩에 표시하고, 사용자가 고른 `code`를 생성 요청의 `districtCodes`에 담는다.

개별 시·군·구는 여러 개 고를 수 있다. ‘서울 전체’처럼 시·도 전체를 고르면 `ALL` 한 개만 남고, 개별 구를 고르면 `ALL`이 해제된다. 시·도를 바꾸면 이전 선택을 지운다. 세종처럼 서버가 ‘전체’만 내려주는 곳도 사용자가 직접 선택한다.

## 밴드 이름

같은 이름으로 여러 밴드를 만들 수 있다. 앱은 이름의 앞뒤 공백을 제거한 뒤 1~20자인지 확인하고, 한글·영문·숫자와 이름 안의 공백을 허용한다. 예를 들어 ` 새벽 세시 `를 입력하면 `새벽 세시`로 생성 요청을 보낸다. 공백만 입력하면 다음 단계로 진행할 수 없다. [서버 PR #37](https://github.com/JECT-Study/highfive-5th-Server/pull/37)

## 밴드 생성 `POST /api/v1/bands`

밴드를 만들고 요청한 회원을 대표자로 등록한 뒤 방 코드를 발급한다. 대표자 배정·방 코드 발급은 서버가 한다.

| 위치 | 이름 | 값 |
| --- | --- | --- |
| Header | Authorization | `Bearer {accessToken}` |
| Header | Content-Type | `application/json` |

### Body

| 필드 | 타입 | 필수 | 설명 |
| --- | --- | --- | --- |
| name | String | O | 앞뒤 공백 제거 후 1~20자, 한글·영문·숫자·공백 허용 |
| genreCodes | String[] | O | 1개 이상, 개수 제한 없음. `ETC`를 고르면 `genreCustomName` 필수 |
| genreCustomName | String | △ | 최대 10자. `ETC`가 없으면 `null` |
| positionCodes | String[] | O | 1개 이상, 개수 제한 없음. `CUSTOM`을 고르면 `positionCustomName` 필수 |
| positionCustomName | String | △ | 최대 10자. `CUSTOM`이 없으면 `null` |
| careerLevel | String | O | `CAREER_LEVEL` 코드 |
| memberCount | Integer | O | 서버는 1~99명을 요구한다. 생성 화면에서는 인원수를 묻지 않으므로 새 밴드는 대표자 1명으로 전송한다. |
| regionCode | String | O | `REGION` 코드 (시·도) |
| districtCodes | String[] | O | 해당 시·도에서 고른 시·군·구 코드 1개 이상을 선택 순서대로 전송. 시·도 전체는 `["ALL"]` |
| introduction | String | O | 최대 200자, 공백만 입력할 수 없음 |
| profileImageUrl | String | X | 업로드 URL 발급에서 받은 `fileUrl`. 건너뛰면 `null` (최대 500자) |

```json
{
  "name": "새벽 세시",
  "genreCodes": ["ROCK", "ETC"],
  "genreCustomName": "시티팝",
  "positionCodes": ["VOCAL", "DRUM"],
  "positionCustomName": null,
  "careerLevel": "Y1_TO_3",
  "memberCount": 1,
  "regionCode": "SEOUL",
  "districtCodes": ["11440"],
  "introduction": "주말에 합주하는 밴드입니다.",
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
  "data": { "bandId": 12, "name": "새벽 세시", "inviteCode": "K7QX" }
}
```

생성 뒤에는 속한 밴드가 생기므로 서버 규칙상 `nextStep`이 `HOME`이 된다 (docs/api/auth-login.md). 응답에 `nextStep`이 없어 앱이 저장된 값을 `HOME`으로 바꾼다.

### 에러

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 400 | COMMON_004 | 필수값 누락, 형식 위반, 없는 코드, 직접 입력 값 누락·형식, 팀원 수 범위 (`errors[].field`·`reason`) | 필드별 안내 |
| 404 | USER_005 | 토큰의 회원이 없음 | 토큰 삭제 후 로그인 화면 |
| 401 | AUTH_002 | 액세스 토큰 만료 | 인터셉터가 재발급 후 다시 요청 |

## 확인 필요

- ~~밴드 사진 업로드 purpose 없음~~ → 2026-12-09 연결: 사진 화면에서 앨범·카메라로 고르면(10MB 이하, jpg·png·heic) "다음"으로 바뀌고, 만들기 직전에 `POST /api/v1/uploads/presigned-url`(`purpose: BAND_PROFILE`)로 받은 주소에 올린 뒤 `fileUrl`을 `profileImageUrl`로 보낸다. 업로드가 실패하면 만들지 않는다(사진 그대로, 다시 누르면 업로드부터). 올린 뒤 생성만 실패하면 같은 사진을 다시 올리지 않는다. dev 서버는 이미지 저장소 전까지 가짜 주소(example.com)를 준다.
- **연주 기간 "5년 이상"**: Figma에는 있고 서버 코드에는 없다. 앱은 서버 목록만 보여 준다.
- **Figma 포지션 칩 "드럼" 중복**: 시안 오타. 서버 목록을 쓰므로 앱에는 영향 없다.
