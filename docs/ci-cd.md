# CI/CD 배포 파이프라인

```
feature 브랜치 → PR 검사 → develop 머지 → 필요할 때 수동 dev 배포
develop → main 머지 → 모바일 변경이 있으면 자동 prod 빌드·업로드
develop push → 웹 dev 자동 배포 (Cloudflare Pages)
```

| 대상 | 트리거 | 동작 |
| --- | --- | --- |
| CI 검증 | PR 및 `develop`·`main` push (각 워크플로의 경로 필터에 해당할 때) | `mobile.yml`, `web.yml`. 명령은 [workflow.md 4절](./workflow.md#4-로컬-검증-pr-전-필수) |
| dev 앱 release | Actions → **App Release** → **Run workflow** → 브랜치 `develop` 선택 | Shorebird dev 빌드 → Fastlane 업로드 → TestFlight · Play 내부 테스트 |
| prod 앱 release | 기존과 같이 `main` push (`apps/mobile/**` 변경 시) 자동 실행 또는 수동 실행 | Shorebird prod 빌드 → Fastlane 업로드 → TestFlight · Play 내부 테스트 |
| 긴급 patch | Actions 탭에서 수동 실행 | Shorebird patch (Dart 코드만) → staging → 검증 후 수동 게시 |
| 웹 dev 배포 | `develop` push (웹 파일 변경 시) 또는 Actions → **web deploy** → **Run workflow** | `pnpm build:dev` → `wrangler pages deploy`로 Pages 배포. [웹 배포](#웹-배포-cloudflare-pages) |

- `develop` → **dev** flavor (`com.ject.highfive.dev`), `main` → **prod** flavor (`com.ject.highfive`). flavor가 달라서 두 앱 동시 설치 가능.
- TestFlight만 배포할 때는 수동 실행에서 **iOS TestFlight만 업로드**를 선택한다. PR을 기기에서 확인할 때는 해당 브랜치를 선택하면 dev 앱으로 올라간다. 빌드 번호는 App Release 실행 번호를 사용한다.
- App Store 심사 제출 · Google Play 출시는 **prod만, 콘솔에서 수동 승인**.

## 스토어 등록 이미지

한국어 iPhone 이미지는 [App Store 스크린샷](../apps/mobile/fastlane/screenshots/ko), Play의 휴대전화·태블릿 스크린샷, 아이콘과 배너는 [Google Play 이미지](../apps/mobile/fastlane/metadata/android/ko-KR/images)에 있다. [폴더블 3장](../apps/mobile/fastlane/manual/google-play/ko-KR/foldable)은 콘솔 등록용이고 [iPad 시안](../apps/mobile/fastlane/reference/ios/ko)은 iPad 지원 시 참고한다.

현재 Figma에는 Play 휴대전화용 이미지가 1장 있다. Figma의 ‘휴대전화 세로 최소 2장’ 기준을 채우려면 같은 기기용 시안이 한 장 더 필요하다. 셋리스트 편집과 관객 티켓 신청·조회가 등장하는 시안은 제출할 빌드에서 해당 흐름을 확인한 뒤 사용한다. [Figma App Store 원본](https://www.figma.com/design/OQPKg0ar0MPA6GXYKMomWW/?node-id=2754-54045) · [Figma Google Play 원본](https://www.figma.com/design/OQPKg0ar0MPA6GXYKMomWW/?node-id=2754-55132)

## 배포가 기대는 앱 설정 (`apps/mobile`)

- flavor `dev`, `prod`: [mobile-architecture.md](./mobile-architecture.md) 참고. 진입점은 `lib/main.dart` 하나 (`--flavor`로 환경 결정)
- Flutter 버전: `.fvmrc`를 Shorebird에 `--flutter-version`으로 넘긴다
- `shorebird.yaml`: flavor별 app_id. 비밀 아님, git에 넣는다. `pubspec.yaml` assets에 포함
- `AndroidManifest.xml`의 INTERNET 권한: release 앱이 patch를 받으려면 필요
- Android release 서명: CI가 `android/key.properties`를 만들면 그 키로, 없으면(로컬) debug 키로 서명 (`android/app/build.gradle.kts`)
- iOS `Release-dev`, `Release-prod`: manual signing, Team `Q4E6NKD9VN`, 프로파일 `Highfive Dev AppStore` / `Highfive AppStore`. Debug·Profile은 그대로
- iOS capability: Push Notifications, Sign in with Apple (`Runner/*.entitlements`). capability를 더하면 Apple Developer의 App ID(dev·prod)에서도 켜고 두 release 프로파일을 다시 만들어 `IOS_PROFILE_*_BASE64` secret을 바꾼다. 안 바꾸면 release 빌드가 서명 단계에서 실패한다

## 웹 배포 (Cloudflare Pages)

2026-12-10에 dev를 연결하고 2026-12-14에 dev 주소 `dev-ticket.highfive-app.link`와 CORS를 마쳤다. prod 배포는 아직 없다.

- 계정: 팀 대표 메일로 만든 Cloudflare 계정. 개인 계정은 Members로 초대해서 쓰고, 개인 메일로 계정을 따로 만들지 않는다.
- 배포 방식: GitHub Actions `web-deploy.yml`이 `pnpm build:dev` 결과(`dist`)를 `wrangler pages deploy --branch=develop`으로 올린다. 처음에는 Cloudflare Pages의 GitHub 연동을 썼지만 2026-12-14 `develop` push가 Cloudflare에 전달되지 않아 바꿨다. 빌드 로그는 Actions의 **web deploy** 실행에, 배포 목록은 Cloudflare 대시보드 → Workers & Pages → `highfive` → Deployments에 있다. 이 Pages 프로젝트는 GitHub 연결이 끊겨 있어(대시보드 `This project is disconnected from your Git account`) Cloudflare가 스스로 배포하지 않는다.
- Cloudflare 쪽 자동 배포(Settings → Builds → Branch control)는 끈다. 켜 두면 GitHub 연동이 살아났을 때 같은 커밋이 두 번 배포된다.
- 저장소에 Cloudflare 설정 파일이 없다. `dist`에 `404.html`이 없으면 Pages가 모르는 경로에 `index.html`을 준다. 2026-12-10에 `/t/...` 같은 깊은 경로가 열리는 것을 확인했다.
- Workers가 아니라 Pages를 쓰는 이유: Workers에 도메인을 붙이려면 도메인 DNS가 Cloudflare에 있어야 한다. `highfive-app.link`의 DNS는 AWS Route 53(BE 관리)에 있고, Pages는 Route 53의 CNAME 하나로 연결된다.

| 항목 | 값 |
| --- | --- |
| 프로젝트 이름 | `highfive` (`web-deploy.yml`의 `--project-name`. 주소의 `highfive-5th-client`와 다르다. 이름은 바꿀 수 없다) |
| Production branch | `develop` |
| Framework preset | None |
| Root directory | `apps/web` |
| Build command | `pnpm build:dev` (`.env`의 dev API를 쓴다) |
| Build output directory | `dist` (앞뒤 공백 없이) |
| 환경 변수 | `NODE_VERSION=24`, `PNPM_VERSION=12.16.1` (`.nvmrc`·`packageManager`와 같게) |
| dev 주소 | `https://dev-ticket.highfive-app.link` (관객에게 주는 주소), `https://highfive-5th-client.pages.dev` (같은 배포) |
| 미리보기 주소 | 배포마다 `https://<해시>.highfive-5th-client.pages.dev`. Actions는 `develop`만 올리므로 PR 브랜치 미리보기는 없다 |

표의 Framework preset·Build command·Build output·환경 변수는 Cloudflare Git 연동이 쓰는 설정이다. Actions 배포는 `apps/web/.nvmrc`·`packageManager`로 같은 명령을 돌린다.

**CORS.** 빌드 결과는 `VITE_API_BASE_URL`을 브라우저에서 바로 부른다. 2026-12-14 dev API가 `https://dev-ticket.highfive-app.link`, `https://highfive-5th-client.pages.dev`, 미리보기 주소(`https://*.highfive-5th-client.pages.dev`)를 허용한다. `localhost`는 허용하지 않으므로 로컬은 `pnpm dev`의 vite 프록시로 부른다. 웹 주소를 새로 만들면 BE에 CORS 추가를 요청한다.

**dev 주소 연결.** 프로젝트 → Custom domains에 `dev-ticket.highfive-app.link`를 넣고, BE가 Route 53에 CNAME(`dev-ticket` → `highfive-5th-client.pages.dev`)을 추가했다. prod 주소도 같은 방법으로 붙이고 CORS에 넣는다.

**prod를 만들 때.** Pages 프로젝트를 하나 더 만들고 Production branch는 `main`, Build command는 `pnpm build`(`.env.production`)로 한다. 그 전에 `.env.production`의 임시 API 주소(`api.highfive.example`)를 실제 prod API 주소로 바꾼다.

### 밴드 초대 링크 검증

두 앱이 같은 서버를 쓰는 동안 `dev-ticket.highfive-app.link/invite/`만 앱에 연결한다. 관객 티켓 `/t/`는 웹에서 연다. 웹을 먼저 배포한 뒤 앱을 배포한다. 호스트 변경 시 Flutter의 `AppEnv.ticketWebHost`, Android의 intent filter와 iOS 두 entitlements의 도메인을 함께 바꾼다.

1. iOS는 두 App ID에서 Associated Domains를 활성화하고 갱신한 배포 프로파일을 등록한다. 서명 단계에서 권한이 빠져 있으면 해당 CI 빌드에서만 도메인 권한을 제거하고 경고한다. 이 경우 웹에서 **앱에서 열기**를 누르면 된다.
2. Android는 Play Console의 **앱 서명 키 인증서** SHA-256을 GitHub Actions 저장소 변수 `PLAY_APP_SHA256`(운영), `PLAY_APP_DEV_SHA256`(개발)에 각각 설정한다. 내부 테스트 업로드 후 Fastlane이 Play의 해당 버전 generatedApks에서 공개 서명 지문만 확인한다. 조회 실패나 서명 키 교체로 여러 지문이 나오면 Play Console에서 대조한다. 업로드·디버그 인증서를 쓰지 않는다. 웹 배포 시 `node tools/generate-assetlinks.mjs`가 설정된 패키지만 등록한다. 변수가 없으면 경고하고 형식이 잘못되면 배포를 중단한다.
3. 배포 후 `/.well-known/apple-app-site-association`과 `/.well-known/assetlinks.json`을 같은 호스트에서 확인한다. 둘 다 리다이렉트 없이 HTTP 200과 JSON으로 응답해야 한다. 해당 앱 ID와 인증서 지문이 있는지 확인한다.
4. 기기에 확인할 앱 한 가지를 설치하고 메시지에서 유효한 초대 주소를 누른다. 앱 종료·실행 중, 로그인 전·후에 합류 확인이 한 번만 뜨는지 확인한다. 미설치 상태에서는 웹의 코드 복사와 스토어 이동을 확인한다. 설치 후 초대 링크를 다시 누른다. 웹의 **앱에서 열기**는 `highfive://app/invite/K7QX` 형식을 쓴다.

## GitHub 설정

### 1. Repository secrets
Settings → Secrets and variables → Actions → New repository secret. 파일은 git에 넣지 않는다.
바이너리 파일은 `base64 -i <파일> | pbcopy`, 텍스트 파일은 `pbcopy < <파일>`로 복사해서 붙여넣는다.

| Secret | 파일 / 값 |
| --- | --- |
| `IOS_DISTRIBUTION_P12_BASE64` | `Highfive_Distribution.p12` (base64) |
| `IOS_P12_PASSWORD` | `비밀번호.txt` |
| `IOS_PROFILE_PROD_BASE64` | `Highfive_AppStore.mobileprovision` (base64) |
| `IOS_PROFILE_DEV_BASE64` | `Highfive_Dev_AppStore.mobileprovision` (base64) |
| `ASC_KEY_ID` | App Store Connect API 키 ID (`highfive-ci`) |
| `ASC_ISSUER_ID` | App Store Connect Issuer ID |
| `ASC_KEY_P8` | `AuthKey_<KEY_ID>.p8` (원문) |
| `ANDROID_KEYSTORE_BASE64` | `highfive-upload.jks` (base64) |
| `ANDROID_KEYSTORE_PASSWORD` | `비밀번호.txt` |
| `ANDROID_KEY_PASSWORD` | keystore 암호와 같음 |
| `ANDROID_KEY_ALIAS` | `highfive-upload` |
| `PLAY_SERVICE_ACCOUNT_JSON` | `highfive-play-ci.json` (원문) |
| `SHOREBIRD_TOKEN` | Shorebird 콘솔(console.shorebird.dev)에서 발급한 API 키 |
| `CLOUDFLARE_ID` | Cloudflare Account ID (대시보드 → Workers & Pages 오른쪽) |
| `CLOUDFLARE_TOKEN` | Cloudflare API 토큰. My Profile → API Tokens → Create Custom Token, 권한 Account · **Cloudflare Pages · Edit** |

Apple Team ID(`Q4E6NKD9VN`)는 비밀이 아니라서 workflow에 직접 적었다.

### 2. Branch protection (`develop`, `main`)
Settings → Branches → Require a pull request + Require status checks: `mobile / check`, `web / check`.

## 처음 한 번은 수동
- Google Play: 첫 AAB는 Play Console에서 직접 업로드해야 API 업로드가 가능.
- App Store Connect: `com.ject.highfive`, `com.ject.highfive.dev` 앱 레코드를 먼저 생성.

## 긴급 patch 절차
1. Actions → **Shorebird Patch** → flavor · platform · 대상 release version(예: `1.0.0+42`) 입력 후 실행
2. staging 트랙에서 검증 (rollback 준비)
3. Shorebird 콘솔에서 stable로 수동 게시 → 설치된 앱 다음 실행 시 반영

네이티브 코드 · 권한 · SDK · 에셋 변경은 patch 불가 → 앱 release로 배포.
배포·patch 기록은 [workflow.md 6절](./workflow.md#6-릴리스긴급-수정)대로 `docs/releases.md`에 남긴다.
