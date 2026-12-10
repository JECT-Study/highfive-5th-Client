# 마이페이지 내 공연과 공연 이력

로그인한 사용자의 밴드가 참여한 공연은 `GET /api/v1/users/me/concerts`로 조회한다. 주최 공연도 포함된다. [서버 PR #73](https://github.com/JECT-Study/highfive-5th-Server/pull/73) · [개발 서버 Swagger](https://dev-api.highfive-app.link/swagger-ui/index.html)

| 섹션 | 요청 | 서버의 순서와 분류 |
| --- | --- | --- |
| 내 공연 | `type=ONGOING` | 가까운 공연부터 표시한다. 날짜 미정인 공연은 끝에 온다. |
| 공연 이력 | `type=PAST` | 공연 다음 날 한국 시간 0시부터 이력에 포함되며 최근 공연이 먼저 온다. |

각 섹션은 `page=1`에서 시작한다. 기본 크기는 10개다. 해당 응답의 `data.hasNext`가 참일 때만 다음 페이지를 요청한다. 화면은 서버가 보낸 분류와 순서를 유지한다.

`data.content[]` 한 항목이 공연 하나다. 같은 공연에 내 밴드 두 팀이 참여하면 그 항목의 `myBands`에 두 팀이 들어간다. 카드와 상세 이동에는 `concertId`를, 주최 표시는 `isHost`를 사용한다. `performDate`, `startTime`, `place`, `region`, `posterImageUrl`은 미정일 수 있다.

내 공연 카드는 공연장 이름(`place`)을 우선 표시한다. 공연장이 비어 있으면 `region`의 지명을 사용하고, `SEOUL` 같은 코드는 공통 지역 목록에서 이름을 찾는다. 장소와 지역을 모두 표시할 수 없으면 기존 장소 미정 안내를 보여 준다. [서버 PR #85](https://github.com/JECT-Study/highfive-5th-Server/pull/85)

상세에서 **이 세션에서 공연 숨기기**를 누르면 현재 로그인 세션의 목록에서도 그 공연이 사라진다. 한 페이지의 공연을 모두 숨겨도 서버가 다음 페이지를 알려주면 더보기는 유지된다.

## 직접 확인

마이페이지의 **내 활동**에서 두 소속 밴드가 함께 참여한 공연이 한 번만 보이고, 날짜 미정 공연이 **내 공연**에 있는지 본다. 한쪽 목록만 10건을 넘는 계정에서는 그쪽 더보기를 눌렀을 때 반대쪽 목록이 유지되는지도 확인한다.
