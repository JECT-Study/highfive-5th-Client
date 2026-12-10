# 소셜 로그인 · 회원가입

`POST /api/v1/auth/login/{provider}`

- dev 서버: `https://dev-api.highfive-app.link` (Swagger `/swagger-ui/index.html`). DB는 개발 중 초기화될 수 있다.
- 애플은 iOS에서만 쓴다 (Android 로그인 화면에는 버튼이 없다).

BE 명세를 앱에서 쓰는 부분만 옮겼다. 명세가 바뀌면 이 파일과 `features/auth/data/dto/login_response_dto.dart`를 같이 고친다.

- 호출 시점: 로그인 화면에서 카카오·구글·애플 SDK 로그인에 성공한 직후
- 하는 일: 소셜 토큰 검증 → 회원 조회(없으면 가입) → 서비스 토큰 발급 → 다음 화면(`nextStep`) 안내
- 신규 가입과 기존 회원 로그인을 같은 API로 처리한다 (응답 형식 동일, `status`·`nextStep`으로 구분)

## 요청

| 위치 | 이름 | 값 |
| --- | --- | --- |
| Header | Content-Type | `application/json` |
| Path | provider | `kakao` / `google` / `apple` (소문자) |
| Body | token | 카카오: ID 토큰 (OpenID Connect) / 구글: ID 토큰 / 애플: identityToken (`@NotBlank`) |
| Body | authorizationCode | 애플만, 선택 (최대 1000자). 서버가 애플 refresh token으로 바꿔 저장했다가 탈퇴 때 폐기한다. 카카오·구글은 보내지 않는다 |

```json
{ "token": "소셜 SDK에서 받은 토큰" }
{ "token": "애플 identityToken", "authorizationCode": "애플 인가 코드" }
```

## 응답 (200)

| 필드 | 타입 | Null | 설명 |
| --- | --- | --- | --- |
| accessToken | String | X | 서비스 액세스 토큰 (JWT, 30분) |
| refreshToken | String | X | 서비스 리프레시 토큰 (JWT, 14일) |
| user.id | Long | X | 사용자 ID |
| user.status | String | X | `PENDING`(약관·프로필 미완료) / `ACTIVE` |
| user.nickname | String | O | 프로필 생성 전 `null` |
| nextStep | String | X | `TERMS` / `PROFILE` / `BAND_START` / `HOME` |

```json
{
  "status": 200,
  "code": "COMMON_000",
  "message": "요청이 성공했습니다.",
  "data": {
    "accessToken": "eyJ...",
    "refreshToken": "eyJ...",
    "user": { "id": 12, "status": "PENDING", "nickname": null },
    "nextStep": "TERMS"
  }
}
```

`nextStep` 계산 규칙 (위에서부터 먼저 맞는 것): 동의 안 한 최신 필수 약관 있음 → `TERMS`, 닉네임 없음 → `PROFILE`, ACTIVE로 속한 밴드 없음 → `BAND_START`, 그 외 → `HOME`.

## 에러

| HTTP | code | 상황 | 앱 처리 |
| --- | --- | --- | --- |
| 400 | AUTH_007 | provider 오류 | 개발 오류. "잠시 후 다시 시도해 주세요" |
| 401 | AUTH_006 | 소셜 토큰 검증 실패 | "소셜 로그인 인증에 실패했어요" 안내 후 로그인 화면 유지 |
| 403 | USER_004 | 탈퇴한 계정 (재가입 정책 결정 전 임시) | "탈퇴한 계정이에요" 안내 |
| 403 | AUTH_010 | 이용 제한 계정. `data`에 `reason`·`restrictedUntil`(시간대 없는 한국 시각, 영구 제한이면 null)·`contactEmail` | 오류 팝업 대신 이용 제한 안내 화면 (Figma 2612:32990). "로그아웃"은 안내를 닫고 로그인 화면으로 돌아간다 |
| 400 | COMMON_004 | token 누락 | 개발 오류. "잠시 후 다시 시도해 주세요" |

연결 실패·시간 초과는 "네트워크 상태를 확인하고 다시 시도해 주세요" (Figma 공통 문구), 그 밖의 오류는 "잠시 후 다시 시도해 주세요". 모두 로그인 화면에 머문다.

## 앱 참고

- 사용자가 소셜 로그인을 취소하면 이 API를 호출하지 않고 로그인 화면에 머문다.
- 받은 두 토큰은 `flutter_secure_storage`에 저장한다 (`SessionRepository`).
- 서버는 `refresh:{userId}`를 덮어쓰므로 새 기기에서 로그인하면 이전 기기의 로그인이 끊긴다 (동시 로그인 불가).
- `nextStep`에 따라 화면을 옮긴다. `TERMS`면 로그인 화면에 약관 동의 시트를 띄운다 (docs/api/terms.md). 프로필·밴드 시작 화면이 생기기 전까지 나머지는 홈으로 간다. `nextStep`은 토큰과 함께 secure storage에 저장한다.
- 구글은 SDK에 서버용(웹) 클라이언트 ID를 `serverClientId`로 넣어야 서버 검증을 통과한다 (`env.dart` `googleServerClientId`).
- 애플은 `sign_in_with_apple`로 identityToken과 authorizationCode를 받는다 (`AppleAuthService`). 이메일·이름은 서버가 쓰지 않아 요청하지 않는다. iOS `Runner.entitlements`·`RunnerRelease.entitlements`에 Sign in with Apple capability가 있어야 하고, App ID(dev·prod)에도 켜져 있어야 한다 (release 프로파일은 [ci-cd.md](../ci-cd.md)).
- 이후 요청은 `Authorization: Bearer {accessToken}`. `AUTH_002`(액세스 토큰 만료)일 때만 `POST /api/v1/auth/refresh` 후 원래 요청을 다시 보낸다. 재발급하면 리프레시 토큰도 바뀌므로 새 값으로 저장한다. 재발급은 `core/network/auth_interceptor.dart`가 한다. 로그아웃은 `POST /api/v1/auth/logout` (Bearer, 본문 없음)이고, 응답과 관계없이 앱의 토큰을 지운다 (`SessionViewModel.logout`). 서버 오류로 세션이 끝날 때는 서버에 알리지 않고 지우기만 한다 (`signOut`). 소셜 SDK 로그아웃은 하지 않는다 (선택 사항).
- 재발급 오류별 처리: `AUTH_004`(만료·이미 쓴 토큰·로그아웃·탈퇴)는 로그인 화면으로. `AUTH_008`(다른 기기에서 로그인)은 로그인 화면에 "다른 기기에서 로그인했어요" 팝업을 띄운다 (Figma 2216:140207). `AUTH_010`(이용 제한)은 서버가 리프레시 토큰을 지우고, 앱은 로그인 화면 대신 이용 제한 안내 화면을 보인다. 일반 API가 403 `AUTH_010`을 줘도 같다. 안내 내용은 `sessionNoticeProvider`가 로그인 화면까지 전한다.
