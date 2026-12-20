# 모집 공고 작성

`POST /api/v1/concerts/{concertId}/recruit-posts`

- dev 서버: `https://dev-api.highfive-app.link` (Swagger `/swagger-ui/index.html`, 태그 `모집 공고`). 2026-11-30 Swagger와 Notion `모집 공고 작성` 초안을 대조했다. 둘이 다르면 Swagger를 따른다.
- BE 명세를 앱에서 쓰는 부분만 옮겼다. 명세가 바뀌면 이 파일과 `features/recruitments/data/dto/`를 같이 고친다.
- 공연당 공고는 하나. 모집 팀 수는 공연 정보(`recruitTeamCount`)를 쓰므로 공고에서 보내지 않는다.
- 서버는 아직 주최 대표자인지 확인하지 않는다(JECT-248 이후 403 `AUTH_005`). 앱은 공연 상세의 `myPermissions.isHostLeader`가 true일 때만 진입 버튼을 보인다.

## 앱 흐름 (Figma)

1. 공연 정보 탭, 공고가 없을 때(`recruitment == null`) "함께할 팀을 모집해보세요" 카드의 **모집 공고 올리기** (1372:3929)
2. "공연 페이지 정보를 불러올까요?" 시트 (1372:4560). 제목·날짜·장르·장소·대관비를 공연 상세 응답에서 보여 준다. 추가 호출 없음.
   - **네, 불러올게요** → 작성 화면
   - **아니요, 수정할게요** → 공연 정보 수정 화면(`AppRoutes.showEdit`). 수정 완료 후 공연 페이지로 돌아오고, 다시 **모집 공고 올리기**를 눌러야 작성할 수 있다.
3. 작성 화면 (1760:8662) → **공고 올리기**
4. 입력 검증과 생성 POST가 성공하면 키보드를 내리고 상단에 **공고가 등록됐어요.** 알림(1760:11329)을 3초 표시한다. SafeArea 아래 6px, 좌우 20px에서 앱바 위에 겹치며 폼·입력값·스크롤·제출 버튼 위치는 유지한다. 기본 높이는 44px이고 큰 글자는 자연스럽게 늘어난다. 알림은 `primaryTintSurface` 배경, `statusPositive` 글자와 밝은 20px 원형 체크를 쓰며 접근성 live region으로 알린다. 표시 중 입력·닫기 버튼의 중복 동작을 막고, 수동 뒤로 가기·화면 폐기·폼 세션 초기화·현재 경로 변경 시 이전 자동 복귀를 버린다. 수정 PUT에는 이 알림을 쓰지 않는다.
5. 알림 후 공연 정보로 자동 복귀한다. 완료 시트와 팀 모집으로 가는 선택은 없다. 작성 화면이 push된 경우 한 번 pop하여 기존 공연 화면의 작성 Future가 끝나고 공연 정보를 다시 읽는다. 직접 연 주소라면 해당 공연 페이지로 이동한다. 화면·세션이 여전히 유효할 때만 `onCreated()`를 한 번 호출한다.

## 요청

| 필드 | 타입 | 필수 | 서버 검증 | 앱에서 |
| --- | --- | --- | --- | --- |
| wantedCareerLevel | String | O | `ANY` / `UNDER_1Y` / `Y1_TO_3` / `OVER_3Y` | 칩 하나 선택: 무관 / 1년 미만 / 1~3년 / 3년 이상 |
| teamTypes | String[] | O | 1개 이상. 중복은 서버가 합침 | 칩 여러 개 선택 (아래 표) |
| deadline | LocalDate | O | 오늘 이후, 공연 날짜 이전(같은 날 가능) | 오늘 이전 날짜는 고를 수 없게 한다. 공연 날짜가 있으면 그 날까지만 |
| description | String | O | 공백 불가, 최대 500자 | 앞뒤 공백을 빼고 보낸다 |

| teamTypes 코드 | 칩 문구 |
| --- | --- |
| FIRST_PERFORMANCE | 첫 공연을 준비하는 팀 |
| EXPERIENCED | 공연 경험이 있는 팀 |
| ACTIVE | 공연 준비에 적극적인 팀 |
| HOBBY | 취미로 활동하는 팀 |
| ORIGINAL_SONGS | 자작곡을 연주하는 팀 |
| ANYONE | 누구나 환영 |

```json
{
  "wantedCareerLevel": "Y1_TO_3",
  "teamTypes": ["FIRST_PERFORMANCE", "ORIGINAL_SONGS"],
  "deadline": "2026-12-01",
  "description": "12월 홍대에서 함께할 팀을 찾습니다."
}
```

## 응답 (201)

| 필드 | 타입 | Null | 설명 |
| --- | --- | --- | --- |
| recruitPostId | Long | X | 만든 공고 ID |

```json
{ "status": 201, "code": "COMMON_000", "message": "요청이 성공했습니다.", "data": { "recruitPostId": 5 } }
```

## 에러

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 400 | COMMON_004 | 필수값 누락, 500자 초과 | `errors[].field`별로 입력칸 아래에 `reason` 표시 |
| 400 | COMMON_001 | 날짜 형식 오류, 없는 코드 | "입력한 내용을 확인해 주세요" (앱이 코드·형식을 고정해 보내므로 보통 생기지 않는다) |
| 400 | RECRUIT_003 | 마감일이 오늘 이전 | 마감일 칸 아래 메시지 |
| 400 | RECRUIT_005 | 마감일이 공연 날짜보다 늦음 | 마감일 칸 아래 메시지 |
| 400 | RECRUIT_006 | 공연 날짜가 이미 지남 | 안내 |
| 404 | CONCERT_001 | 공연 없음(삭제 포함) | 안내 후 이전 화면 |
| 409 | RECRUIT_002 | 삭제하지 않은 공고가 이미 있음 | 안내 후 공연 페이지 새로고침 |
| 403 | AUTH_005 | 주최 대표자가 아님 (JECT-248 이후) | 안내 |

모든 실패에서 입력값은 그대로 두고 다시 누를 수 있게 한다. 공고 올리기는 요청 중 다시 누를 수 없다.

## Figma와 다른 점 (BE를 따른다)

- 공고 소개 글자 수: Figma `x/200`, 서버 최대 500자 → 500으로 표시.
- 이런 팀이면 좋아요: Figma 칩 5개, 서버 코드 6개(`ANYONE` 누구나 환영) → 6개 모두 보인다.

## 아직 없는 것

- 팀 모집 탭 목록(`GET /api/v1/recruit-posts`): 지금은 탭으로만 이동한다.
- 공고 보기·관리(`GET`/`PUT`/`DELETE /api/v1/recruit-posts/{id}`, `POST .../close`): JECT-190에서.
