import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

/// 받은 푸시 하나. 화면·도메인을 모르는 형태로만 넘긴다.
class PushMessage {
  const PushMessage({this.title, this.body, this.data = const {}});

  final String? title;
  final String? body;

  /// 서버가 함께 보낸 값 (예: 알림 종류).
  final Map<String, Object?> data;
}

/// 푸시 권한·토큰·수신을 다루는 기술 기반. 어떤 알림을 보일지는 모른다.
abstract interface class PushService {
  /// OS 권한 창을 띄운다. 이미 정했으면 창 없이 지금 값을 돌려준다. 허용이면 true.
  Future<bool> requestPermission();

  /// 지금 OS 권한이 허용인지. 창을 띄우지 않는다.
  Future<bool> isPermitted();

  /// OS가 아직 묻지 않았는지 (허용도 거부도 안 함). 이때만 OS 권한 창이 뜬다.
  /// 이미 거부했으면 다시 물어도 창이 뜨지 않아 iOS 설정에서만 켤 수 있다.
  Future<bool> canRequestPermission();

  /// 이 기기의 푸시 토큰. 권한이 없거나 받을 수 없으면 null.
  Future<String?> token();

  Stream<String> get tokenRefreshes;

  /// 로그아웃할 때 토큰을 버려 이전 계정으로 푸시가 오지 않게 한다.
  Future<void> deleteToken();

  /// 앱이 켜져 있을 때 받은 푸시. OS 배너는 띄우지 않는다.
  Stream<PushMessage> get foregroundMessages;

  /// 사용자가 눌러서 앱을 연 푸시. 꺼진 앱을 연 푸시는 [initialMessage]로 받는다.
  Stream<PushMessage> get openedMessages;

  /// 꺼진 앱을 연 푸시. 한 번만 돌려주고 그다음은 null이다.
  Future<PushMessage?> initialMessage();
}

/// Firebase Cloud Messaging 구현. `Firebase.initializeApp`이 성공했을 때만 만든다.
class FirebasePushService implements PushService {
  FirebasePushService(this._messaging);

  final FirebaseMessaging _messaging;

  @override
  Future<bool> requestPermission() async =>
      _isAllowed((await _messaging.requestPermission()).authorizationStatus);

  @override
  Future<bool> isPermitted() async => _isAllowed(
    (await _messaging.getNotificationSettings()).authorizationStatus,
  );

  @override
  Future<bool> canRequestPermission() async =>
      (await _messaging.getNotificationSettings()).authorizationStatus ==
      AuthorizationStatus.notDetermined;

  static bool _isAllowed(AuthorizationStatus status) =>
      status == AuthorizationStatus.authorized ||
      status == AuthorizationStatus.provisional;

  @override
  Future<String?> token() => _messaging.getToken();

  @override
  Stream<String> get tokenRefreshes => _messaging.onTokenRefresh;

  @override
  Future<void> deleteToken() => _messaging.deleteToken();

  @override
  Stream<PushMessage> get foregroundMessages =>
      FirebaseMessaging.onMessage.map(_toMessage);

  @override
  Stream<PushMessage> get openedMessages =>
      FirebaseMessaging.onMessageOpenedApp.map(_toMessage);

  @override
  Future<PushMessage?> initialMessage() async {
    final message = await _messaging.getInitialMessage();
    return message == null ? null : _toMessage(message);
  }

  static PushMessage _toMessage(RemoteMessage message) => PushMessage(
    title: message.notification?.title,
    body: message.notification?.body,
    data: Map.unmodifiable(message.data),
  );
}

/// Firebase를 시작하지 못했을 때(설정 없음·테스트). 권한은 거부, 토큰·수신은 없다.
class UnavailablePushService implements PushService {
  const UnavailablePushService();

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<bool> isPermitted() async => false;

  @override
  Future<bool> canRequestPermission() async => false;

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get tokenRefreshes => const Stream.empty();

  @override
  Future<void> deleteToken() async {}

  @override
  Stream<PushMessage> get foregroundMessages => const Stream.empty();

  @override
  Stream<PushMessage> get openedMessages => const Stream.empty();

  @override
  Future<PushMessage?> initialMessage() async => null;
}
