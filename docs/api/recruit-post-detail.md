# 모집 공고 상세

- dev 서버: `https://dev-api.highfive-app.link` (Swagger `/swagger-ui/index.html`, 태그 `모집 공고`). 2026-12-01 Swagger 기준. 목록은 [recruit-post-list.md](./recruit-post-list.md), 관리(수정·마감·삭제)는 [recruit-post-manage.md](./recruit-post-manage.md).
- 기능명세서 15 (JECT-192): 공고를 고르면 공연 정보(날짜·지역·장르·장소·대관비)와 모집 팀의 밴드 프로필을 본다. 마감된 공고도 열린다.

## 앱 흐름 (Figma)

1. 들어오는 곳: 팀 모집 탭·검색 결과의 공고 카드, 공연 페이지 모집 현황 카드의 **공고 보기** (1297:6169). 주소는 `/recruit/:postId`, 하단 탭 없는 전체 화면.
2. 위에서부터 포스터 → 태그·제목·`장르 | 지역` → 모집 현황 카드(`ProgressCard공고열람` 1954:18824) → 이런 팀을 찾아요(팀 유형 칩·원하는 연주 기간·공고 소개) → 공연 정보(날짜·시간·장소·대관비) → 참여 밴드.
3. 아래 버튼은 공고에 따라 세 가지다.
   - 내 공고 (1957:11295, `isMine`): `내 공고` 태그, **공고 관리**(공연 페이지와 같은 시트 → 수정 화면·마감·삭제 팝업) · **받은 문의 전체 보기**.
   - 다른 팀 공고 (1958:19035): **찜** · **문의하기**.
   - 마감 공고 (1959:19283): `마감` 태그, **찜** · **모집 마감된 공고예요**(비활성).
4. 찜은 먼저 바꿔 보이고 서버에 보낸다. 응답 전에는 다시 눌러도 보내지 않고, 실패하면 되돌리고 안내한다. 성공하면 뒤에 열린 목록 카드도 같은 값으로 바꾼다.
5. 공고 수정에서 돌아오면, 마감하면 다시 읽는다. 삭제하면 이전 화면으로 간다. 공연 페이지에서 들어왔다면 돌아갈 때 공연 페이지도 다시 읽는다.

## 공고 상세 `GET /api/v1/recruit-posts/{recruitPostId}`

응답 `data`(`RecruitPostDetailResponse`) 중 앱이 쓰는 필드:

| 필드 | 화면 |
| --- | --- |
| status (`RECRUITING`/`CLOSED`) | `모집 중`·`마감` 태그, 아래 버튼 |
| deadline | `D-30` (오늘이면 `D-DAY`, 지났으면 숨김) |
| wantedCareerLevel · teamTypes · description | 이런 팀을 찾아요. 앱이 모르는 코드는 빼고 서버 순서대로 |
| joinedTeamCount · recruitTeamCount (둘 다 주최 팀 제외) | `N팀 확정, M팀 더 모집 중`. 확정은 주최 팀을 더한다(공연 페이지와 같은 셈) |
| concert { title, genres, performDate, startTime, endTime, place, address, region, rentalFee, posterImageUrl } | 제목·장르·지역·공연 정보. 비었으면 `미정` |
| teams[] { isHost, band { bandId, name, profileImageUrl } } | 참여 밴드(라인업 순서), 주최 배지. 삭제된 밴드는 빠지고 회색 원으로만 센다 |
| isFavorite | 찜 |
| isMine | 내 공고 화면 (서버는 아직 항상 false) |
| canInquire | 문의하기 활성. 앱은 마감이면 값과 상관없이 막는다 |

`teams[].setlist`는 셋리스트 기능(JECT-234) 전까지 늘 비어 읽지 않는다.
팀당 대관비는 `rentalFee ÷ (recruitTeamCount + 1)`(주최 팀 포함 전체 팀 수, 소수점 버림)로 앱이 계산한다.

찜은 목록과 같은 `PUT|DELETE /api/v1/recruit-posts/{recruitPostId}/favorite` (recruit-post-list.md).

## 에러

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 404 | RECRUIT_001 | 공고 없음·삭제된 공고·공연이 삭제된 공고 | "공고를 찾을 수 없어요. 이미 삭제된 공고일 수 있어요." + 이전 화면으로 |
| - | 그 밖 | 네트워크·서버 오류 | 읽기: 실패 안내 + 다시 시도 / 찜: 되돌리고 "찜하지 못했어요" |

마감·삭제 오류는 recruit-post-manage.md와 같다.

## 앱 결정·Figma와 다른 점 (PR에 적는다)

- `isMine`이 아직 항상 false라 실제 서버에서는 내 공고 화면이 보이지 않는다. 서버가 채우면 그대로 보인다. 지금은 dev `MOCK_CONCERT=true`의 목업 공고로 확인한다.
- `canInquire`가 내 밴드 공고인지 아직 보지 않는다. 그 사이 내 공고에도 문의하기가 보일 수 있다(서버가 `CHAT_002`로 막는다).
- **받은 문의 전체 보기**는 메시지함의 받은 문의 탭을 연다. 서버는 현재 계정이 받은 공고·밴드 문의를 함께 반환한다. 공고별 필터와 건수는 제공하지 않는다. [메시지함 API](./chat.md)
- **문의하기** — 다른 팀의 열린 공고에서 문의하기를 누르면 대표 밴드가 하나일 때 바로 문의하고, 둘 이상이면 발신 밴드를 고른다. 문의 API가 반환한 방으로 이동한다. 개발용 목업 공고에서는 실제 문의를 생성하지 않는다. [채팅 연동](./chat.md)
- 참여 밴드를 누르면 해당 밴드의 프로필을 연다.
- 마감 공고 모집 현황: Figma(1959:19283)는 `1팀 더 모집 중`이지만 공연 페이지 카드와 같이 `N팀 확정, 모집 마감`으로 보이고 빈자리 점선 원을 숨긴다.
- **공고 관리** 버튼: Figma 폭 112에 버튼 옆 여백 30을 두면 글자가 잘려 글자 폭에 맞췄다.
- 찜 꺼짐 아이콘: 목록 카드는 회색 채운 아이콘, 상세는 Figma대로 선 아이콘(`bookmark_line.svg`, Figma에서 받은 그대로 20×20 틀에 넣음).
- 모집 현황 카드 원은 최대 8개까지 그린다(팀이 많으면 카드를 넘친다).
- 공고 관리 시트를 `shared/widgets/show/recruit_post_manage_sheet.dart`로 옮겼다(공연 페이지·공고 상세가 같이 쓴다). 공연 페이지 모집 현황 카드에 **공고 보기** 버튼을 더했다(Figma 1297:6169).
