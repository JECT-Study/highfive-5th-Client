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

## dev 목업 `MOCK_ACCOUNT`

탈퇴 API가 없어 흐름을 끝까지 보려면 dev에서 켠다. prod에서는 값과 무관하게 꺼진다. 모르는 이름이면 앱 시작 때 실패한다.

```
fvm flutter run --flavor dev --dart-define=MOCK_ACCOUNT=solo
```

| 값 | 탈퇴하기를 누르면 |
| --- | --- |
| `blocked` | 위임 제한 팝업 (소음공장, 팀원 3명) |
| `solo` | 확인 팝업 + 함께 삭제되는 밴드 (롹롹) |
| `member` | 확인 팝업만 (대표자인 밴드 없음) |
| `live` | 확인은 실제 서버(내 밴드·밴드 프로필)로 하고 탈퇴만 흉내 |

탈퇴는 서버에 보내지 않고 성공으로 본다 → 로그아웃되고 로그인 화면으로 간다. 서버 계정은 그대로라 같은 계정으로 다시 로그인하면 이전 계정으로 들어간다.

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
- 로그인 계정 종류(kakao·apple·google)를 `GET /users/me`에 넣어 줄 수 있는지. 지금은 앱이 로그인할 때 누른 버튼을 기억한다 (이전 버전에서 로그인한 사람은 다시 로그인할 때까지 그 줄을 숨긴다).
- 제한 팝업의 "팀원 N명"은 나를 뺀 팀원 수로 보인다. 밴드 생성 때 입력한 `memberCount`가 아니라 실제 합류한 사람 수다.
- Figma 확인 팝업(2183:18200)에는 "함께 삭제되는 밴드"가 없다. 명세대로 회색 안내 상자 위에 빨간 글자로 이름을 넣었다.
- 탈퇴한 사용자 표시("탈퇴한 사용자"·기본 프로필 사진)를 서버가 이름을 바꿔 줄지, 앱이 표시할 값(예: `nickname: null` + 상태)을 받을지.
- 대표자 위임 버튼(`PUT /bands/{bandId}/leader`)은 아직 앱 어디에도 없다. 위임하러 가기로 밴드 프로필을 열어도 위임할 수 없다.

## 설정 화면에서 함께 바뀐 것

| 줄 | 지금 |
| --- | --- |
| 계정 > 로그인 계정 | 로그인할 때 누른 버튼(kakao·apple·google)을 세션과 함께 보안 저장소에 둔다 (`auth.provider`). 로그아웃·탈퇴·계정 전환 때 토큰과 같이 지운다. 모르면 "계정" 묶음을 숨긴다 |
| 이용약관 · 개인정보 처리방침 | `GET /api/v1/terms`에서 `code`가 `SERVICE`·`PRIVACY`인 약관의 `contentUrl`을 WebView로 연다 (`/settings/terms/:code`). 주소가 아직 null이면 "약관 내용을 준비 중이에요." |
| 문의하기 | 메일 앱을 `highfive.jjak@gmail.com`으로 연다. 메일 앱이 없으면 주소를 복사하고 안내한다 |
| 공지사항 | 화면·API가 없어 그대로 "준비 중" |

## PR에 적을 것

- 제목 `[WIP][JECT-207] 설정 계정·약관·문의·탈퇴`. JECT-205 위에 쌓았다 (설정 화면이 205에만 있다). 205가 develop에 합쳐진 뒤 base를 develop으로 바꾼다.
- 탈퇴 API가 없어 확인 팝업의 탈퇴하기는 "탈퇴 기능은 준비 중이에요."만 보인다. 대표자 확인(내 밴드·밴드 프로필 조회)은 실제 API다.
- 위임하러 가기는 밴드 프로필 화면(JECT-186)이 develop에 없어 "준비 중"이다. 합쳐지면 router의 `onOpenBand: null`을 `AppRoutes.bandOf`로 바꾼다. 위임 버튼은 그 화면에도 아직 없다.
- 확인 팝업 문구는 명세의 굵은 글씨를 따랐다 (Figma 2183:18200보다 길다). "함께 삭제되는 밴드"는 Figma에 없어 안내 띠 위 빨간 글자로 넣었다.
- 두 팝업은 Figma `Dialog`라 공용 `AppDialog`를 쓴다. 공용 `AppDialog`에 `notice`(회색 안내 띠, Caption-1 가운데 정렬)·`warning`(빨간 글자)을 더했다. 둘 다 없는 기존 팝업은 그대로다. 느낌표는 원 없이 `AppIcons.exclamation`.
- 입금 확인·환불 요청 토글은 명세상 주최 대표자·계좌 주인에게만 해당하지만, 역할을 알 API가 없어 205처럼 모두에게 보인다.
- 팀원에게 한 줄 알림 (AGENTS 11): `Session`에 `provider` 추가·`SecureStore.providerKey`, `Term`에 `code` 추가, `TermsDetailView` 본문을 `TermWebPage`로 분리, 공용 `AppDialog`에 `notice`·`warning` 추가, DI에 `AccountService`·`AccountRepository`, 라우트 `/settings/terms/:code`, 새 기능 폴더 `features/account`.
