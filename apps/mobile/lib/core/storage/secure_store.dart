import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 인증 정보 저장소. 토큰은 여기에만 둔다 (prefs·로그 금지).
/// 키 이름은 이 파일의 상수만 쓴다.
class SecureStore {
  SecureStore(this._storage);

  final FlutterSecureStorage _storage;

  // 재발급은 같은 세대를 유지하고, 로그인·로그아웃은 저장을 기다리기 전에 세대를 바꾼다.
  int _sessionGeneration = 0;
  bool _sessionReadable = true;
  int get sessionGeneration => _sessionGeneration;

  Future<void> _pending = Future.value();

  /// 토큰 쌍과 온보딩 상태를 읽거나 바꾸는 작업이 서로 끼어들지 않게 한다.
  Future<T> withSessionStorage<T>(Future<T> Function() operation) {
    final result = _pending.then((_) => operation());
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> replaceSession(Future<void> Function() operation) {
    final generation = ++_sessionGeneration;
    // 첫 키 삭제부터 실패할 수 있다. 성공이 확인되기 전에는 이전 키를 사용하지 않는다.
    _sessionReadable = false;
    return withSessionStorage(() async {
      await operation();
      if (generation == _sessionGeneration) _sessionReadable = true;
    });
  }

  static const accessTokenKey = 'auth.accessToken';
  static const refreshTokenKey = 'auth.refreshToken';

  /// 로그인 뒤 거쳐야 할 화면 (`TERMS` 등). 토큰과 같이 저장하고 같이 지운다.
  static const nextStepKey = 'auth.nextStep';

  /// 로그인한 소셜 계정 종류 (`kakao` 등). 토큰과 같이 저장하고 같이 지운다.
  static const providerKey = 'auth.provider';

  /// 녹화를 거부한 계정. SDK가 익명 상태여도 타인의 답을 재사용하지 않는다.
  static const analyticsDeclinedByKey = 'analytics.declinedBy';

  Future<String?> read(String key) async {
    if (!_sessionReadable) return null;
    final generation = _sessionGeneration;
    final value = await _storage.read(key: key);
    return generation == _sessionGeneration ? value : null;
  }

  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  Future<void> delete(String key) => _storage.delete(key: key);
}
