# 회원 탈퇴 (JECT-207)

2026-12-03 dev Swagger(`https://dev-api.highfive-app.link/swagger-ui/index.html`)에는 탈퇴 API가 없다. `GET /api/v1/users/me`의 `status`에 `WITHDRAWN`만 있다. 앱은 탈퇴 전 확인·팝업·탈퇴 후 로그아웃까지 만들고, 탈퇴 요청은 "준비 중"으로 막아 둔다. API가 생기면 `AccountRepository.withdraw()`만 바꾼다.

## 앱이 하는 일

| 단계 | 지금 | API가 생기면 |
| --- | --- | --- |
| 탈퇴하기를 누르면 | `GET /api/v1/users/me/bands`로 내가 대표자인 밴드를 찾고, 그 밴드마다 `GET /api/v1/bands/{bandId}`의 `members`로 다른 팀원이 있는지 본다 | 서버가 한 번에 알려 주면 그 API로 바꾼다 (아래 제안) |
| 팀원이 있는 밴드의 대표자 | 제한 팝업 "대표자를 먼저 위임해 주세요" (밴드 이름·팀원 수) | 같음 |
| 혼자인 밴드의 대표자 | 확인 팝업에 "함께 삭제되는 밴드" 이름을 보인다 | 같음 |
| 확인 팝업의 탈퇴하기 | "준비 중이에요." 안내만 보인다 | 탈퇴 요청 → 성공하면 세션을 지우고 로그인 화면 |
| 위임하러 가기 | 밴드 프로필 화면(`/bands/:bandId`, JECT-186)이 develop에 없어 "준비 중" 안내 | 그 밴드 프로필을 연다 |

확인은 화면 표시용이다. 대표자 제한·밴드 삭제의 최종 판단은 서버가 한다 (서버가 거절하면 제한 팝업을 다시 보인다).

## BE에 제안하는 API

### 탈퇴

```
DELETE /api/v1/users/me
→ 200 { "status": 200, "code": "COMMON_000", "data": { "deletedBands": [{ "bandId": 3, "name": "롹롹" }] } }
```

- 성공하면 회원정보·소속 밴드·찜·채팅 권한을 지우고 리프레시 토큰을 무효화한다. 앱은 응답과 상관없이 저장된 토큰을 지운다.
- 팀원이 있는 밴드의 대표자면 409, 예: `USER_006`, `data.blockingBands: [{ "bandId", "name", "memberCount" }]` (앱이 제한 팝업에 보인다).

### (선택) 탈퇴 전 확인

```
GET /api/v1/users/me/withdrawal
→ { "blockingBands": [{ "bandId", "name", "memberCount" }], "deletedBands": [{ "bandId", "name" }] }
```

지금은 앱이 밴드 수만큼 `GET /bands/{bandId}`를 부른다. 서버가 한 번에 주면 요청이 하나로 줄고 판단 기준이 서버와 같아진다.

## BE·기획에 물어볼 것

- 탈퇴 API 경로·응답·에러 코드 (위 제안). 대표자 제한 에러에 밴드 이름을 담아 줄 수 있는지.
- 로그인 계정 종류(kakao·apple·google)를 `GET /users/me`에 넣어 줄 수 있는지. 지금은 앱이 로그인할 때 누른 버튼을 기억한다 (이전 버전에서 로그인한 사람은 다시 로그인할 때까지 빈칸).
- 제한 팝업의 "팀원 N명"은 나를 뺀 팀원 수로 보인다. 밴드 생성 때 입력한 `memberCount`가 아니라 실제 합류한 사람 수다.
- Figma 확인 팝업(2183:18200)에는 "함께 삭제되는 밴드"가 없다. 명세대로 안내 상자 아래에 이름을 넣었다.
- 탈퇴한 사용자 표시("탈퇴한 사용자"·기본 프로필 사진)를 서버가 이름을 바꿔 줄지, 앱이 표시할 값(예: `nickname: null` + 상태)을 받을지.
- 대표자 위임 버튼(`PUT /bands/{bandId}/leader`)은 아직 앱 어디에도 없다. 위임하러 가기로 밴드 프로필을 열어도 위임할 수 없다.
