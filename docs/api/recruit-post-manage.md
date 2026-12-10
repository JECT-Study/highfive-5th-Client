# 모집 공고 수정·마감·삭제

- dev 서버: `https://dev-api.highfive-app.link` (Swagger `/swagger-ui/index.html`, 태그 `모집 공고`). 2026-11-30 Swagger 기준. 작성은 [recruit-post-create.md](./recruit-post-create.md).
- 기능명세서 13: 주최 대표자만 공고를 수정·마감·삭제한다. 사용자에게 보이는 상태는 모집 중·마감 두 가지다.
  모집 팀 수가 다 차도 자동으로 마감되지 않는다. 마감·삭제한 공고의 문의 채팅은 메시지함에 남는다.
- 서버는 아직 주최 대표자인지 확인하지 않는다(JECT-248 이후 403 `AUTH_005`). 앱은 공연 상세의 `myPermissions.isHostLeader`일 때만 공고 관리 버튼을 보인다.

## 앱 흐름 (Figma, 페이지 `와이어프레임 New/컴포넌트` 11/8 pm 확정 영역)

1. 공연 정보 탭, 공고가 있으면 모집 현황 카드에 **공고 관리** (1297:6169). 주최 대표자만.
   Figma의 **공고 보기**는 공고 상세 화면이 생기면 붙인다.
2. 공고 관리 시트 (1330:3818): 공연 제목, **공고 수정** / **모집 마감** / **공고 삭제**.
   마감된 공고는 수정·마감을 누를 수 없고 삭제만 된다.
3. 공고 수정 → 작성과 같은 폼을 공고 상세 값으로 채운 화면. 버튼 **수정 완료**.
   Figma 수정 화면(1448:5924)의 공연 정보·모집 팀 수·셋리스트는 공고 API가 받지 않아 넣지 않는다. 공연 정보는 정보 수정에서 고친다.
4. 모집 마감 → "모집을 마감할까요?" 팝업 (1330:3882) → **마감하기**
5. 공고 삭제 → "공고를 삭제할까요?" 팝업 (1330:3897) → **삭제하기**
6. 성공하면 공연 페이지 모집 현황을 다시 읽는다. 삭제하면 "함께할 팀을 모집해보세요" 카드로 돌아가 새 공고를 쓸 수 있다.

## 공고 상세 `GET /api/v1/recruit-posts/{recruitPostId}`

수정 폼을 채우는 데만 쓴다. 앱에서 읽는 필드:

| 필드 | 타입 | 설명 |
| --- | --- | --- |
| recruitPostId | Long | |
| status | String | `RECRUITING` / `CLOSED` (마감일이 지났거나 직접 마감) |
| wantedCareerLevel | String | 작성과 같은 코드 |
| teamTypes | String[] | 작성과 같은 코드 |
| deadline | LocalDate | |
| description | String | |
| concert.performDate | LocalDate? | 마감일 상한. 미정이면 null |

그 밖에 모집 현황·공연 정보·참여 밴드·`isFavorite`·`isMine`(지금은 항상 false)·`canInquire`가 있다. 공고 상세 화면에서 쓴다.

## 수정 `PUT /api/v1/recruit-posts/{recruitPostId}`

본문은 작성과 같다(전체 교체). 성공 `200`, `data`는 빈 객체.

## 마감 `POST /api/v1/recruit-posts/{recruitPostId}/close`

본문 없음. 다시 여는 기능은 없다. 성공 `200`.

## 삭제 `DELETE /api/v1/recruit-posts/{recruitPostId}`

마감된 공고도 지울 수 있다. 데이터는 지우지 않고 삭제 상태로만 남긴다. 성공 `200`.

## 에러

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 404 | RECRUIT_001 | 공고 없음(이미 삭제 포함) | 안내 후 공연 페이지 새로고침 |
| 400 | RECRUIT_004 | 이미 마감된 공고 (수정·마감) | 안내 후 공연 페이지 새로고침 |
| 400 | COMMON_004 · COMMON_001 · RECRUIT_003 · RECRUIT_005 | 수정 입력 오류 | 작성과 같다 |
| 403 | AUTH_005 | 주최 대표자 아님 (JECT-248 이후) | 안내 |

마감·삭제는 같은 요청을 다시 보내도 `RECRUIT_004`·`RECRUIT_001`로 끝나 두 번 반영되지 않는다.

## 아직 없는 것

- 공고 상세 화면(Figma 1957:11295)과 팀 모집 목록(1372:7890): 마감 표시·문의하기 끄기는 이 화면들에서 한다.
- 공고 수정 시 참여 팀 알림 (Figma 수정 화면 안내 문구): 서버 알림 기능.
