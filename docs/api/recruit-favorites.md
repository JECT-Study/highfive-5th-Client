# 저장한 공고 (찜 목록)

- dev 서버: `https://dev-api.highfive-app.link` (Swagger `/swagger-ui/index.html`, 태그 `모집 공고`·`모집 공고 찜`). 2026-12-07 Swagger 기준. 찜 버튼은 [recruit-post-list.md](./recruit-post-list.md), 공고 상세는 [recruit-post-detail.md](./recruit-post-detail.md).
- 기능명세서 18 (JECT-195 화면, JECT-292 API 연결): 공고 카드의 찜 버튼으로 저장한 공고를 모아 보고, 바로 공고 상세로 들어간다.

## API

| 하는 일 | 호출 |
| --- | --- |
| 내 찜 목록 | `GET /api/v1/users/me/recruit-post-favorites?page=1&size=20` |
| 찜 / 찜 해제 | `PUT` / `DELETE /api/v1/recruit-posts/{recruitPostId}/favorite` |

- 응답은 공고 목록과 같은 `PageResponseRecruitPostSummaryResponse` (`content`·`hasNext`·`totalElements` …). 카드 변환도 `RecruitPostSummaryDto`를 같이 쓴다.
- 서버가 최근 찜 순으로 주고, `isFavorite`은 늘 true, 마감 공고는 `status: CLOSED`로 남고, 삭제된 공고·공연은 빠진다.
- `page`는 1부터, `size`는 최대 100. 앱은 `RecruitFavoriteRepository.pageSize`(20)씩 읽는다.
- dev·prod 모두 `RemoteRecruitFavoriteRepository`다. 메모리 예시 저장소는 테스트 전용(`test/features/recruitments/fake_recruit_favorite_repository.dart`)으로 옮겼다.

## 다음 페이지 (무한 스크롤)

- 목록 끝에서 300 남으면 다음 페이지를 읽는다(팀 모집 탭과 같다). 읽는 중에는 맨 아래 로딩, 실패하면 `더 불러오기`.
- 실패한 뒤에는 스크롤마다 다시 보내지 않고 `더 불러오기`로만 다시 읽는다.
- 서버 페이지는 번호(page)로만 나뉘어, 찜을 풀면 뒤 공고가 앞으로 당겨진다. `지금 페이지 + 1`을 읽으면 공고를 건너뛰므로
  **서버에 찜으로 남은 카드 수 ÷ 20 + 1**번째 페이지를 읽고 이미 있는 공고는 뺀다. 보내는 중인 카드는 세지 않는다(적게 세면 겹친 공고만 다시 온다).
- 보이는 카드를 모두 뺐는데 서버에 더 있으면 빈 화면 대신 처음부터 다시 읽는다.
- `마감된 공고도 목록에 남아요.`는 목록 끝(`hasNext`가 false)에서만 보인다.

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

- 찜 목록 API는 JECT-292에서 연결했다 (위 "API").
- 명세는 "찜 해제 → 바로 목록에서 삭제"지만 Figma(1439:10922)는 안내가 떠 있는 동안 카드를 선 아이콘으로 남긴다. 둘을 합쳐 안내가 닫힐 때 뺀다.
- 문구는 Figma를 따른다: 명세 "찜한 공고"·"찜을 해제했어요" → Figma "저장한 공고"·"저장을 해제했어요".
- 마이페이지 프로필(이름·장르·수정하기)은 마이페이지 작업 범위라 넣지 않았다. 탭(내 활동·저장한 공고)만 더했다.
- 빈 화면 설명 글자는 팀 모집 탭 빈 화면(`RecruitEmptyState`)과 같은 스타일을 쓴다(Figma는 12px 회색).
- **공용 변경 (팀원 공유):**
  - `ShowListItem` 상태 태그를 둥근 태그 → 네모 태그(`ShowListItemTag`, Figma TagSquare)로, 찜 안 함 아이콘을 회색 채움 → 선 아이콘(`bookmarkLine`)으로. 팀 모집 탭 Figma(1946:17693)도 같아 목록도 함께 바뀐다.
  - `AppNotice`에 밑줄 글자 버튼(`actionLabel`·`onAction`) 추가.
  - `AppIcons.bookmarkLine`(192와 같은 파일·같은 줄), `AppIcons.emptyBookmark` 추가.
  - 191의 `_PostCard`를 `RecruitPostCard`로 분리. develop(192) 머지 때 카드 `onTap`을 `RecruitPostCard`로 옮겼다.
  - 공고 상세가 열린 목록에 찜·마감·삭제를 옮기는 대상에 저장한 공고를 더했다 (`RecruitPostChangeTarget`, 192의 팀 모집 탭·검색 목록과 같은 방식).
- 로그아웃 정리: 목록 상태는 화면 ViewModel(autoDispose)에만 있고, 저장소는 아무것도 담아 두지 않는다. 다시 들어오면 새 계정의 찜 목록을 처음부터 읽는다.
