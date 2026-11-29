# 코드로 밴드 합류

`GET /api/v1/bands/invite/{inviteCode}` · `POST /api/v1/bands/join`

> **앱이 제안한 계약이다. 서버에는 아직 없다** (2026-11-29 dev Swagger 기준). 앱은 이 계약대로 만들고 가짜 저장소(`FakeBandJoinRepository`)로 돌린다. BE가 확정하면 이 파일과 밴드 합류 DTO를 같이 고치고 DI를 실제 저장소로 바꾼다. 경로·필드·에러 코드 이름은 모두 가칭이다.

- 기능명세서 5번 (JECT-185, 원본 JECT-74). 대표자 승인 없이 바로 팀원이 된다.
- 호출 시점: `nextStep`이 `BAND_START`일 때 온보딩 2/3 "코드로 합류하기"에 4자리를 넣고 "다음".
- 순서: 코드로 밴드 조회 → "이 밴드가 맞나요?" 시트 → 시트의 "다음"으로 합류 → 합류 완료 팝업 → "홈으로 가기"로 홈. Figma는 팝업을 홈 위에 그렸지만 밴드 생성처럼 밴드 시작 화면 위에 띄운다.
- 방 코드는 밴드 생성 응답의 `inviteCode`와 같다 (docs/api/band-create.md): 영문 대문자+숫자 4자리. 앱은 입력을 대문자로 바꾸고, 4자리가 되기 전에는 "다음"을 꺼 둔다.

## 코드로 밴드 조회 `GET /api/v1/bands/invite/{inviteCode}`

읽기만 한다. 확인 시트에 보여 줄 밴드 요약을 받는다. 없는 코드·이미 속한 밴드는 여기서 걸러 시트를 열지 않는다.

| 위치 | 이름 | 값 |
| --- | --- | --- |
| Header | Authorization | `Bearer {accessToken}` |
| Path | inviteCode | 4자리 방 코드 |

### 응답 (200)

| 필드 | 타입 | Null | 설명 |
| --- | --- | --- | --- |
| bandId | Long | X | 밴드 ID |
| name | String | X | 밴드 이름 |
| profileImageUrl | String | O | 밴드 사진. 없으면 `null` |
| leaderNickname | String | X | 대표자 닉네임 |
| genreNames | String[] | X | 장르 표시 이름. 직접 입력(`ETC`)은 입력한 이름 |
| careerLevelName | String | X | 연주 기간 표시 이름 |
| introduction | String | X | 밴드 소개 |

```json
{
  "status": 200,
  "code": "COMMON_000",
  "message": "요청이 성공했습니다.",
  "data": {
    "bandId": 12,
    "name": "소음공장",
    "profileImageUrl": null,
    "leaderNickname": "김스피커",
    "genreNames": ["락/인디"],
    "careerLevelName": "1~3년 연주",
    "introduction": "홍대에서 활동하는 4인조 락 밴드예요."
  }
}
```

표시용 요약이라 코드 대신 이름을 받는 안이다. 코드로 받으면 앱이 코드 목록(`GET /api/v1/codes`)을 한 번 더 불러야 한다.

### 에러

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 404 | BAND_INVITE_001 | 없는 코드 | 입력칸 아래 "존재하지 않는 코드예요. 다시 확인해 주세요." |
| 409 | BAND_INVITE_002 | 이미 속한 밴드 | 입력칸 아래 "이미 합류한 밴드예요." |
| 400 | COMMON_004 | 형식이 아닌 코드 | 앱이 4자리 전에는 부르지 않는다. 오면 없는 코드와 같이 안내 |
| 401 | AUTH_002 | 액세스 토큰 만료 | 인터셉터가 재발급 후 다시 요청 |

## 밴드 합류 `POST /api/v1/bands/join`

요청한 회원을 팀원으로 등록한다. 쓰기 명령이라 시트의 "다음" 버튼 → ViewModel 메서드로만 부르고, 진행 중에는 다시 누르지 못하게 한다. 조회 뒤 코드가 바뀌거나 그 사이 합류했을 수 있어 여기 결과가 최종 판단이다.

| 위치 | 이름 | 값 |
| --- | --- | --- |
| Header | Authorization | `Bearer {accessToken}` |
| Header | Content-Type | `application/json` |

### Body

| 필드 | 타입 | 필수 | 설명 |
| --- | --- | --- | --- |
| inviteCode | String | O | 조회에 쓴 4자리 방 코드 |

```json
{ "inviteCode": "FFGQ" }
```

### 응답 (200)

| 필드 | 타입 | Null | 설명 |
| --- | --- | --- | --- |
| bandId | Long | X | 합류한 밴드 ID |
| name | String | X | 밴드 이름 |

```json
{
  "status": 200,
  "code": "COMMON_000",
  "message": "요청이 성공했습니다.",
  "data": { "bandId": 12, "name": "소음공장" }
}
```

합류 뒤에는 속한 밴드가 생기므로 밴드 생성과 같이 `nextStep`이 `HOME`이 된다. 앱이 저장된 값을 `HOME`으로 바꾼다.

### 에러

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 404 | BAND_INVITE_001 | 조회 뒤 코드가 사라짐 | 시트를 닫고 입력칸에 없는 코드 안내 |
| 409 | BAND_INVITE_002 | 이미 속한 밴드 (중복 요청 포함) | 시트를 닫고 입력칸에 이미 합류 안내 |
| 404 | USER_005 | 토큰의 회원이 없음 | 토큰 삭제 후 로그인 화면 |
| 401 | AUTH_002 | 액세스 토큰 만료 | 인터셉터가 재발급 후 다시 요청 |

## 확인 필요

- **API 전체**: 위 두 API를 BE와 확정한다. 특히 조회를 따로 둘지(Figma의 확인 시트 때문에 필요), 에러 코드 이름, 요약을 이름으로 줄지 코드로 줄지.
- **"이미 합류한 밴드" 화면**: Figma에 시안이 없다. 앱은 없는 코드와 같은 자리(입력칸 아래 빨간 안내)에 보여 준다.
- **팀원 수 상한**: 밴드 생성의 `memberCount`(1~20)를 넘어 합류할 때 막을지. 앱은 서버 판단을 따른다.
- **마이페이지 [내 밴드]**: 기능명세서는 합류 후 목록에 추가된다고 하지만 그 화면이 아직 없다.
- **합류 팝업 "밴드 프로필 보기"**: 밴드 프로필 화면이 아직 없어 버튼을 꺼 둔다.
