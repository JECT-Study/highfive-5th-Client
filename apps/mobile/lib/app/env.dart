import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// 빌드 환경. 보통 `--flavor dev|prod`(네이티브 flavor)로 정한다.
enum Flavor { dev, prod }

/// 환경별 설정값. 앱 시작 시 한 번 만들어 get_it에 등록한다.
///
/// 네이티브 flavor(dev/prod)가 앱 ID·이름을 분리한다. `--flavor`를 주면 Flutter가
/// `FLUTTER_APP_FLAVOR`를 넣어 주므로 그 값을 먼저 읽는다.
/// `--dart-define=FLAVOR`는 flavor 없이 도는 테스트·도구용으로만 남겨 둔다.
class AppEnv {
  const AppEnv({
    required this.flavor,
    required this.apiBaseUrl,
    this.ticketWebHost = devTicketWebHost,
    required this.kakaoNativeAppKey,
    this.kakaoMapJavascriptKey = '797d6db4c8c8228ebdd523d8a77317d5',
    required this.googleIosClientId,
    required this.googleServerClientId,
    this.chatFakeEnabled = false,
    this.concertMockEnabled = false,
    this.notificationMockEnabled = false,
    this.accountMock = '',
    this.mixpanelToken = '',
  });

  /// `FLUTTER_APP_FLAVOR` → `FLAVOR` 순서로 읽고, 둘 다 없으면 dev.
  /// 모르는 값이면 앱 시작 시 바로 실패한다.
  factory AppEnv.fromEnvironment() {
    const name = bool.hasEnvironment('FLUTTER_APP_FLAVOR')
        ? String.fromEnvironment('FLUTTER_APP_FLAVOR')
        : String.fromEnvironment('FLAVOR', defaultValue: 'dev');
    return AppEnv.forFlavorName(name);
  }

  /// flavor 이름으로 환경값을 고른다. 모르는 이름이면 [ArgumentError].
  factory AppEnv.forFlavorName(String name) {
    return switch (Flavor.values.byName(name)) {
      Flavor.dev => const AppEnv(
        flavor: Flavor.dev,
        chatFakeEnabled: bool.fromEnvironment('CHAT_FAKE'),
        concertMockEnabled: bool.fromEnvironment('MOCK_CONCERT'),
        notificationMockEnabled: bool.fromEnvironment('MOCK_NOTIFICATIONS'),
        accountMock: String.fromEnvironment('MOCK_ACCOUNT'),
        // dev 서버. DB는 개발 중 초기화될 수 있다.
        apiBaseUrl: 'https://dev-api.highfive-app.link',
        kakaoNativeAppKey: '8f7351ffe7f85cf74698761a2029c90e', // Dev 키
        googleIosClientId: '620350281095-0h5cs8o86celcea40kv3u22gp3994n3a.apps.googleusercontent.com',
        googleServerClientId: _googleServerClientId,
      ),
      Flavor.prod => const AppEnv(
        flavor: Flavor.prod,
        // TODO(BE): prod 서버가 준비되기 전까지 스토어 빌드도 dev 서버를 쓴다. prod API 주소가 확정되면 교체
        apiBaseUrl: 'https://dev-api.highfive-app.link',
        kakaoNativeAppKey: '68320ddfa8016bae212ff9306cf24c8d', // Default 키
        googleIosClientId: '620350281095-gadtuaqoi2aatm5bcgapgcgcq14eem35.apps.googleusercontent.com',
        googleServerClientId: _googleServerClientId,
        mixpanelToken: '69075538a22df31997d31e958e86cc32', // Mixpanel prod 프로젝트
      ),
    };
  }

  final Flavor flavor;

  /// 채팅을 실서버 대신 fake 세션으로 돌린다. 명시적 dev fake만 허용하며
  /// prod에서는 이 값과 무관하게 실서버를 쓴다.
  final bool chatFakeEnabled;

  /// 홈 운영 카드 데모와 마이페이지의 예시 공연을 켜고, 예시 공연의 모집 공고를 메모리로 쓴다.
  /// 앱에서 만든 공연이 아직 서버로 가지 않아 공고 흐름을 확인할 공연이 없을 때 쓴다.
  /// `--dart-define=MOCK_CONCERT=true`로만 켜고, prod에서는 이 값과 무관하게 실서버를 쓴다.
  final bool concertMockEnabled;

  /// 알림 화면에 종류별 합성 알림을 보인다. 알림 목록 API가 없어 칩·날짜 묶음을 확인할 때 쓴다.
  /// `--dart-define=MOCK_NOTIFICATIONS=true`로만 켜고, prod에서는 이 값과 무관하게 빈 목록이다.
  final bool notificationMockEnabled;

  /// 실제 계정을 지우지 않고 탈퇴 흐름을 볼 때의 경우 이름 (`blocked`·`solo`·`member`·`concert`·`live`).
  /// 비어 있으면 끈다. `--dart-define=MOCK_ACCOUNT=solo`처럼 켜고, prod에서는 이 값과 무관하게 끈다.
  final String accountMock;
  final String apiBaseUrl;

  /// 두 flavor 모두 dev API를 쓰는 동안 같은 공개 티켓 웹을 사용한다.
  /// 운영 API 전환 시 해당 서버에서 발급한 slug를 받는 웹 호스트도 함께 바꾼다.
  static const devTicketWebHost = 'dev-ticket.highfive-app.link';
  final String ticketWebHost;

  /// 카카오 네이티브 앱 키. 같은 값이 네이티브 설정에도 있다 (iOS 빌드 설정
  /// `KAKAO_NATIVE_APP_KEY`, Android `build.gradle.kts`의 `manifestPlaceholders`). 바꿀 때 셋 다 바꾼다.
  final String kakaoNativeAppKey;

  /// 카카오맵 JavaScript SDK용 공개 키. 콘솔에 등록한 웹 도메인에서만 쓴다.
  final String kakaoMapJavascriptKey;

  /// Google OAuth iOS 클라이언트 ID (bundle ID별). iOS 빌드 설정 `GOOGLE_REVERSED_CLIENT_ID`에
  /// 뒤집은 값이 같이 있다. Android는 패키지명·SHA-1로 Google 콘솔에서 알아보므로 코드에 ID가 없다.
  final String googleIosClientId;

  /// Mixpanel 프로젝트 토큰 (공개 클라이언트 키). prod에만 두고 dev는 비워
  /// 개발 중 이벤트·녹화가 운영 퍼널에 섞이지 않게 한다. 비어 있으면 분석·녹화를 켜지 않는다 (`app/di.dart`의 `startAnalytics`).
  final String mixpanelToken;

  /// Google OAuth 웹(서버) 클라이언트 ID. 로그인 ID 토큰이 이 서버용으로 나오고 BE가 이 값으로 검증한다.
  final String googleServerClientId;

  static const _googleServerClientId =
      '620350281095-d3ubpmrm04ipo0gakrommsd3l7qjs4h0.apps.googleusercontent.com';

  bool get isDev => flavor == Flavor.dev;

  /// dev이고 [concertMockEnabled]일 때만 목업 공연을 쓴다.
  bool get usesConcertMock => isDev && concertMockEnabled;

  /// dev이고 [notificationMockEnabled]일 때만 예시 알림을 쓴다.
  bool get usesNotificationMock => isDev && notificationMockEnabled;

  /// dev이고 [accountMock]이 있을 때만 탈퇴를 흉내 낸다.
  bool get usesAccountMock => isDev && accountMock.isNotEmpty;

  /// 채팅 WebSocket(STOMP) 주소. API와 같은 호스트의 `/ws` (docs/api/chat.md).
  String get chatSocketUrl {
    final api = Uri.parse(apiBaseUrl);
    return api
        .replace(scheme: api.scheme == 'http' ? 'ws' : 'wss', path: '/ws')
        .toString();
  }

  /// Firebase(푸시) 설정. Firebase 프로젝트 `highfive-514104`의 앱별 값이다.
  /// 콘솔에서 받은 google-services.json · GoogleService-Info.plist 값을 옮겼다 (네이티브 파일은 두지 않는다).
  /// 웹·데스크톱 등 앱이 없는 플랫폼이면 null이고 푸시를 쓰지 않는다.
  FirebaseOptions? firebaseOptions(TargetPlatform platform) =>
      switch ((flavor, platform)) {
        (Flavor.dev, TargetPlatform.android) => _firebaseAndroid(
          '1:620350281095:android:f9955670d75106f42aaf22',
        ),
        (Flavor.prod, TargetPlatform.android) => _firebaseAndroid(
          '1:620350281095:android:fe7978f693eed1f52aaf22',
        ),
        (Flavor.dev, TargetPlatform.iOS) => _firebaseIos(
          appId: '1:620350281095:ios:df7c08cfcefc00052aaf22',
          bundleId: 'com.ject.highfive.dev',
        ),
        (Flavor.prod, TargetPlatform.iOS) => _firebaseIos(
          appId: '1:620350281095:ios:387573df659321c22aaf22',
          bundleId: 'com.ject.highfive',
        ),
        _ => null,
      };

  static const _firebaseProjectId = 'highfive-514104';
  static const _firebaseSenderId = '620350281095';
  static const _firebaseStorageBucket = 'highfive-514104.firebasestorage.app';

  static FirebaseOptions _firebaseAndroid(String appId) => FirebaseOptions(
    apiKey: 'AIzaSyAd7fq6Ls3-fNu5_rhnX0DR9QJkUManDkI',
    appId: appId,
    messagingSenderId: _firebaseSenderId,
    projectId: _firebaseProjectId,
    storageBucket: _firebaseStorageBucket,
  );

  static FirebaseOptions _firebaseIos({
    required String appId,
    required String bundleId,
  }) => FirebaseOptions(
    apiKey: 'AIzaSyCj1ODpd9us_MUG-AHS_877LYyyF6R33oM',
    appId: appId,
    messagingSenderId: _firebaseSenderId,
    projectId: _firebaseProjectId,
    storageBucket: _firebaseStorageBucket,
    iosBundleId: bundleId,
  );
}
