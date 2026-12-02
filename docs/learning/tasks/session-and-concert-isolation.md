# 계정 전환 중인 요청과 개발용 공연

[JECT-269 · 계정 전환 시 이전 요청 차단 및 개발용 공연 목업 격리](https://ject04.atlassian.net/browse/JECT-269)

같은 사용자의 토큰 재발급과 다른 계정의 로그인을 구분해야 한다. 둘 다 저장된 토큰 문자열은 달라진다. 서버가 어떤 응답을 보냈는지만으로는 원래 요청을 다시 보내도 되는지 판단할 수 없다.

이번 브랜치에서는 요청을 **시작할 때** 세션 번호를 잡는다. 로그인·로그아웃이 시작되면 번호를 바꾸고, 같은 사용자의 재발급은 번호를 유지한다. 그래서 A의 늦은 응답은 버릴 수 있고, 동시에 만료된 B의 여러 요청에는 한 번 재발급한 결과를 쓸 수 있다. Dio 5.11.1의 `Options.compose`에서 요청별 `extra`를 만드는 시점도 확인했다. [요청 구성](../../../apps/mobile/lib/core/network/dio_client.dart) · [인증 처리](../../../apps/mobile/lib/core/network/auth_interceptor.dart)

목업 공연을 삭제했을 때 목록에서만 카드가 남은 원인은 두 화면이 서로 다른 저장소를 읽었기 때문이다. 두 저장소를 테스트에서 따로 주입하면 운영 코드의 배선 오류를 놓친다. 실제 앱 조립 함수와 세션 Scope로 들어가서 목업 공연의 조회·수정·삭제와 일반 공연의 원격 위임을 함께 확인한다. [공연 세션 연결](../../../apps/mobile/lib/app/concert_session_scope.dart) · [DI 회귀 테스트](../../../apps/mobile/test/app/dev_mock_concert_session_test.dart)

## 직접 확인

`apps/mobile`에서 아래 명령을 실행한다.

```sh
fvm flutter test --flavor dev test/core/network/auth_interceptor_session_test.dart test/app/dev_mock_concert_session_test.dart
```

- 인증이 실패하면 원 요청이 보관한 세션 번호와 현재 저장소 번호, 재발급 후 쓰기 순서를 확인한다. 판정에는 토큰 원문이 필요하지 않다.
- 공연 목업은 로그인한 dev 앱을 `fvm flutter run --flavor dev --dart-define=MOCK_CONCERT=true`로 실행한다. 내 공연에서 예시 공연의 제목을 바꾸고 목록에서 다시 확인한다. 그 공연을 삭제하면 같은 세션의 목록에서 사라져야 한다. 테스트는 HTTP 대역을 사용해 이 흐름에서 예시 공연의 조회·저장 요청이 원격으로 전송되는지도 검사한다.

최신 develop 기준 커밋 `3a93950`에서 기존 모바일 테스트 1,895건을 확인했다. 수정 후 dev 전체 테스트는 1,947건 통과했다. 전체 포맷·정적 분석·import 검사가 통과했고, 별도 복사본에서 다시 생성한 Dart 파일 32개가 작업본과 일치했다.

브랜치의 자동 검사와 사용자의 직접 확인은 별도다. 실기기의 키체인, 실제 서버의 데이터 반영과 배포는 이 검증에 포함하지 않는다.
