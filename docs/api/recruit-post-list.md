# 팀 모집 탭 공고 목록·팀 검색·찜

- dev 서버: `https://dev-api.highfive-app.link` (Swagger `/swagger-ui/index.html`, 태그 `모집 공고`). 2026-12-01 Swagger 기준. 작성은 [recruit-post-create.md](./recruit-post-create.md), 관리는 [recruit-post-manage.md](./recruit-post-manage.md).
- 기능명세서 14 (JECT-191, 원본 JECT-84): 팀 모집 탭에 공고 올린 공연만 보이고, 필터·검색·페이징으로 찾고, 카드에서 찜한다.

## 앱 흐름 (Figma)

1. 하단 탭 **팀 모집** (1946:17693): 필터 줄(전체 필터 아이콘 · 공연 지역 · 연주 장르 · 연주 기간) → **공고 N / 팀 N** 탭 → `최신순` → 카드 목록.
   끝에 닿으면 다음 페이지, 당기면 처음부터 다시 읽는다.
2. 필터 칩을 누르면 필터 시트 (1770:20012). 고르는 값은 시트 안에만 있고 **공고 N개 보기**를 눌러야 목록에 반영한다.
   N은 고르는 중인 조건으로 서버에 묻는다. 칩을 빠르게 여러 번 눌러도 마지막 조건만 묻도록 300ms 기다린다.
3. 카드의 찜(북마크)을 누르면 먼저 바꿔 보이고 서버에 보낸다. 응답 전에는 같은 카드를 다시 눌러도 보내지 않고, 실패하면 되돌린다.
4. 상단 검색 아이콘 → 검색 화면 (1946:17714, 하단 탭 없음). 검색어는 **키보드 검색 버튼**을 눌러야 보낸다(입력할 때마다 보내지 않는다).
   검색 결과 (1946:17725)는 팀 모집 탭과 같은 필터·탭·목록.
5. 빈 상태·오류: 목록 실패 (1436:8249), 조건에 맞는 공고 없음 + 필터 초기화 (1436:8377), 검색 결과 없음 + 다른 키워드로 검색하기 (1436:8406).
   조건 없이 비면 "아직 올라온 공고가 없어요" (Figma 없음).
6. 공고·팀 탭은 같은 조건을 쓴다. 조건이 바뀌면 두 목록 모두 처음부터 다시 읽고, 이전 조건의 늦은 응답은 버린다.

## 공고 목록 `GET /api/v1/recruit-posts`

최신 등록순, 페이지 단위. 삭제된 공고·공연은 빠지고 마감 공고는 기본으로 포함된다.

| 쿼리 | 타입 | 설명 |
| --- | --- | --- |
| region | String? | 공연 지역 코드 하나 (`GET /api/v1/codes?types=REGION`, 시·도 단위) |
| genre | String[]? | `ROCK` `INDIE` `METAL` `PUNK` `POP` `JAZZ` `ETC`. 같은 이름 반복(`genre=ROCK&genre=INDIE`), 하나라도 맞으면 포함 |
| careerLevel | String[]? | `UNDER_1Y` `Y1_TO_3` `OVER_3Y` (`ANY` 공고는 늘 포함되어 앱은 보내지 않는다) |
| keyword | String? | 공연 제목·지역(공연 주소). 최대 50자, 앱이 잘라 보낸다 |
| hideClosed | Boolean | 마감 공고 숨기기. 기본 false, 마감일이 오늘인 공고는 남는다 |
| page / size | Int | page는 1부터(최대 10000), size 기본 10·최대 100. 앱은 20 |

응답 `data`: `content[]`, `page`, `size`, `totalElements`(탭 숫자), `totalPages`, `hasNext`.
`content[]`(`RecruitPostSummaryResponse`) 중 앱이 쓰는 필드: `recruitPostId`, `title`, `posterImageUrl`, `genres`, `region`(표시 글자),
`status`(`RECRUITING`/`CLOSED`), `deadline`(D-day), `wantedCareerLevel`, `joinedTeamCount`·`recruitTeamCount`(`N팀 더 모집`), `isFavorite`.
`isMine`은 서버가 아직 항상 false라 쓰지 않는다.

## 팀 검색 `GET /api/v1/recruit-posts/bands`

쿼리는 공고 목록과 같다(`hideClosed` 없음). `keyword`는 밴드 이름에서 찾고, `careerLevel`에 `ANY`가 있으면 거르지 않는다. 없는 지역 코드는 빈 목록.
`content[]`(`BandSummaryResponse`): `bandId`, `name`, `profileImageUrl`, `genres`, `careerLevel`(`UNDER_1Y`·`Y1_TO_3`·`OVER_3Y`·`OVER_5Y`), `region`(코드), `memberCount`.

## 찜 `PUT|DELETE /api/v1/recruit-posts/{recruitPostId}/favorite`

본문 없음, 성공 `200`. 같은 요청을 여러 번 보내도 결과가 같다(이미 찜했어도·찜하지 않았어도 성공). 마감 공고도 찜할 수 있다.

## 에러

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 400 | COMMON_004 | 목록에 없는 코드, 50자 넘는 키워드, 범위 밖 page | 목록 실패 안내 + 다시 시도하기 |
| 404 | RECRUIT_001 | 찜하려는 공고가 없음(삭제 포함) | 카드를 목록에서 빼고 "삭제된 공고예요." |
| - | 그 밖 | 네트워크·서버 오류 | 목록: 실패 안내 + 다시 시도하기 / 다음 페이지: 목록 끝 `더 불러오기` / 찜: 되돌리고 안내 |

## 앱 결정·Figma와 다른 점

- 공연 지역: Figma는 구 단위(서울 → 마포구)지만 서버 코드는 시·도 단위라 시·도 칩만 보인다.
- 정렬: 서버는 최신 등록순만 줘서 `최신순 ▾` 드롭다운 없이 글자만 둔다.
- `내 공고` 태그(1895:10106): `isMine`이 항상 false라 보이지 않는다.
- "선택한 지역에 공고가 없어요"(1436:8314)는 설명이 네트워크 문구라 쓰지 않고 "조건에 맞는 공고가 없어요"로 합쳤다.
- 검색어 강조(1895:10106)·찜 목록 화면(명세 18)은 이 작업에 없다. 카드를 누르면 공고 상세([recruit-post-detail.md](./recruit-post-detail.md))로 간다.
- 팀 탭 카드는 Figma가 없어 공고 카드 모양을 빌려 쓴다(찜 없음). 밴드 프로필 화면이 없어 눌리지 않는다.
- 최근 검색어는 메모리에만 둔다. 기기에 저장하면 로그아웃 후 다른 계정에 보여 로그아웃 정리 규칙을 어긴다. 저장하려면 로그아웃 때 지우는 방법을 먼저 정한다.
