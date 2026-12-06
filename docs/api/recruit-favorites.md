# 저장한 공고 (찜 목록)

- dev 서버: `https://dev-api.highfive-app.link` (Swagger `/swagger-ui/index.html`, 태그 `모집 공고`). 2026-12-06 Swagger 기준. 찜 버튼은 [recruit-post-list.md](./recruit-post-list.md), 공고 상세는 [recruit-post-detail.md](./recruit-post-detail.md).
- 기능명세서 18 (JECT-195): 공고 카드의 찜 버튼으로 저장한 공고를 모아 보고, 바로 공고 상세로 들어간다.

## 상태: 목록 API 대기 (입구는 숨겨서 합친다)

**찜 목록 API가 없다.** Swagger에는 찜 걸기·풀기(`PUT|DELETE /api/v1/recruit-posts/{recruitPostId}/favorite`)만 있고,
`GET /api/v1/recruit-posts`에도 찜만 거르는 조건이 없다. 그래서 화면은 `RecruitFavoriteRepository` 뒤에 두고:

- 기본(dev·prod): `UnavailableRecruitFavoriteRepository`. 늘 실패하는 화면을 열지 않도록 라우터가 **팀 모집 탭의 저장 아이콘과 마이페이지 `저장한 공고` 탭을 숨긴다** (`/my?tab=saved`로 바로 열어도 내 활동만 보인다). 찜 걸기·풀기(목록 카드·공고 상세)는 실제 API라 그대로 쓴다.
- dev + `--dart-define=MOCK_CONCERT=true`: `FakeRecruitFavoriteRepository` → Figma 예시 공고 3개를 메모리로. 합성 ID가 서버로 나가지 않게 기본 앱에는 등록하지 않고, ID는 음수다(#56 목업 규칙). 목업 세션에는 이 공고가 없어 상세를 열면 `공고를 찾을 수 없어요`가 보인다.

API가 생기면 Remote 구현 하나를 더하고 `app/di.dart`를 바꾼 뒤 `app/router.dart`의 `showsFavorites`를 지운다. 찜 걸기·풀기는 이미 있는 `RecruitPostService.addFavorite/removeFavorite`를 쓴다.

**BE에 요청할 API (명세 18 기준):** 내 찜 목록, 최근 찜 순, 마감 공고 포함(마감 표시), 삭제된 공고 제외, 개인 단위(같은 밴드 팀원끼리 따로).
카드에 쓰는 필드는 목록 API의 `RecruitPostSummaryResponse`와 같다.

## 앱 흐름 (Figma)

1. 들어오는 곳: 팀 모집 탭 오른쪽 위 저장 아이콘 (1946:17693) → 마이페이지 `저장한 공고` 탭 (`/my?tab=saved`). 마이페이지에서 탭을 바꿔도 된다.
2. 목록 (1439:10778): 공고 카드(팀 모집 탭과 같은 `RecruitPostCard`) + 맨 아래 "마감된 공고도 목록에 남아요." 당겨서 새로고침.
3. 카드를 누르면 공고 상세 (`/recruit/:postId`, JECT-192). 상세에서 찜을 풀면 바로 빠지고(되돌리기 안내 없음), 마감하면 `마감`으로 남고, 삭제하면 빠진다. 다시 찜하거나 실패로 되돌리면 목록을 다시 읽는다.
4. 찜 해제 (1439:10922): 누르면 바로 선 아이콘으로 바뀌고 서버에 보내며, "저장을 해제했어요. 되돌리기" 안내(`Notice` 1439:11322)가 아래 탭 위에 뜬다.
   - 되돌리기 → 다시 찜.
   - 되돌리지 않고 안내가 닫히면(4초) 목록에서 빠진다.
   - 실패하면 되돌리고 안내. 지워진 공고면 목록에서 뺀다.
5. 비었을 때 (1436:8523): "아직 저장한 공고가 없어요" + **공고 둘러보기** → 팀 모집 탭.

## 앱 결정·Figma와 다른 점 (PR에 적는다)

- 찜 목록 API 없음 → UI만, [WIP]. 위 "BE에 요청할 API".
- 명세는 "찜 해제 → 바로 목록에서 삭제"지만 Figma(1439:10922)는 안내가 떠 있는 동안 카드를 선 아이콘으로 남긴다. 둘을 합쳐 안내가 닫힐 때 뺀다.
- 문구는 Figma를 따른다: 명세 "찜한 공고"·"찜을 해제했어요" → Figma "저장한 공고"·"저장을 해제했어요".
- 마이페이지 프로필(이름·장르·수정하기)은 마이페이지 작업 범위라 넣지 않았다. 탭(내 활동·저장한 공고)만 더했다.
- 빈 화면 설명 글자는 팀 모집 탭 빈 화면(`RecruitEmptyState`)과 같은 스타일을 쓴다(Figma는 12px 회색).
- 예시 공고의 `어쿠스틱` 장르는 앱 장르 코드에 없어 `기타`로 보인다.
- **공용 변경 (팀원 공유):**
  - `ShowListItem` 상태 태그를 둥근 태그 → 네모 태그(`ShowListItemTag`, Figma TagSquare)로, 찜 안 함 아이콘을 회색 채움 → 선 아이콘(`bookmarkLine`)으로. 팀 모집 탭 Figma(1946:17693)도 같아 목록도 함께 바뀐다.
  - `AppNotice`에 밑줄 글자 버튼(`actionLabel`·`onAction`) 추가.
  - `AppIcons.bookmarkLine`(192와 같은 파일·같은 줄), `AppIcons.emptyBookmark` 추가.
  - 191의 `_PostCard`를 `RecruitPostCard`로 분리. develop(192) 머지 때 카드 `onTap`을 `RecruitPostCard`로 옮겼다.
  - 공고 상세가 열린 목록에 찜·마감·삭제를 옮기는 대상에 저장한 공고를 더했다 (`RecruitPostChangeTarget`, 192의 팀 모집 탭·검색 목록과 같은 방식).
- 로그아웃 정리: 목록 상태는 화면 ViewModel(autoDispose)에만 있다. 메모리 예시 저장소는 MOCK_CONCERT 전용이라 계정이 바뀌어도 같은 예시를 보인다.
