# 홈 · 지금 팀을 모집 중인 공연

- dev 서버: `https://dev-api.highfive-app.link` (Swagger `/swagger-ui/index.html`, 태그 `모집 공고`). 2026-12-03 Swagger 기준. 목록 API 자체는 [recruit-post-list.md](./recruit-post-list.md).
- JECT-196: 모집 중인 공고를 홈에서 가로 카드로 보여준다. 공고를 고르면 공고 상세, 전체 보기는 팀 모집 탭. 공고가 없으면 섹션을 숨긴다.

## 앱 흐름 (Figma 1371:7201 `진행 중/공연있음`)

1. 홈 맨 아래 `ListRow`(제목 `지금 팀을 모집 중인 공연` + 오른쪽 화살표) → 가로로 넘기는 `CardSmall`(이미지 · 제목 · `12.20(일) · 2팀 남음`).
2. 제목 줄을 누르면 팀 모집 탭으로 간다(홈의 `모집 중인 공연 찾기`와 같다).
3. 카드를 누르면 공고 상세(`/recruit/:postId`)를 연다. 상세는 JECT-192에 있어 **아직 연결하지 않았다**(아래).
4. 읽는 중·실패·공고 없음이면 섹션을 통째로 숨긴다(위 간격 포함). 홈에는 오류 안내를 띄우지 않는다.
5. 다시 읽는 때: 다른 탭·화면에서 홈으로 돌아올 때, 앱으로 돌아올 때. 다시 읽는 동안·실패해도 보이던 카드는 남긴다.

## 공고 목록 `GET /api/v1/recruit-posts`

팀 모집 탭과 같은 API·저장소(`RecruitPostListRepository.fetchPage`)를 쓴다.

| 요청 | 값 |
| --- | --- |
| hideClosed | `true` (마감 공고 빼기) |
| page / size | `1` / `20` (저장소 기본). 홈은 앞 10개만 보인다 |
| region · genre · careerLevel · keyword | 보내지 않음 (최신순 전체) |

| 응답 필드 (`RecruitPostSummaryResponse`) | 카드 |
| --- | --- |
| title | 제목 |
| posterImageUrl | 이미지. 없으면 회색 칸 |
| performDate | `12.20(일)`. 형식이 다르거나 없으면 뺀다 (이 PR에서 모델에 추가) |
| recruitTeamCount − joinedTeamCount | `N팀 남음`. 0이면 뺀다 |
| status | 서버가 빼도 응답 사이 마감된 공고는 앱이 한 번 더 거른다 |

## 앱 결정·Figma와 다른 점 (PR에 적는다)

- **`팀당 약 20만원` 없음**: 목록 응답에 대관비가 없다(Swagger 전체에서 대관비는 공고 상세·공연 상세에만 있다). 백엔드가 이 값을 주는 API를 따로 만든다고 해서 그때 붙인다. 카드(`HomeShowCardSmall.priceLabel`)는 이미 자리가 있다.
- **카드 → 공고 상세 미연결**: 상세 화면·경로는 JECT-192에 있고 아직 develop에 없다. 섹션은 `onOpenPost` 콜백만 받고 라우터가 지금 null을 넘긴다(카드가 버튼이 아님). 192·196 중 나중에 머지되는 PR이 `router.dart`에 `context.push(AppRoutes.recruitDetailOf('$id'))` 한 줄을 넣는다.
- 제목 줄은 공통 `AppListRow`를 쓴다. Figma 왼쪽 여백 20은 맞췄고, 화살표 칸이 Figma 44 / `AppListRow` 52라 화살표가 4px 왼쪽에 있다.
- 토큰에 없는 간격: 위 카드와 28 → 24(`x6`), 카드 사이 9 → 8(`x2`).
- dev `MOCK_CONCERT=true`의 목업 공고는 목록 API에 없어 홈에도 보이지 않는다(팀 모집 탭과 같다).
