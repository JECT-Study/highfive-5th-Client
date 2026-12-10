import 'package:flutter/foundation.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// Apple 로그인 호출. iOS에서만 쓴다 (로그인 화면이 Android에서는 버튼을 숨긴다).
///
/// Xcode의 Sign in with Apple capability(`Runner.entitlements`)와 App ID 설정이 있어야 한다.
class AppleAuthService {
  /// Apple identityToken과 authorizationCode를 돌려준다. 사용자가 취소하면 null.
  ///
  /// 서버는 identityToken으로 검증하고, authorizationCode는 탈퇴 때 Apple 토큰을 폐기하려고 저장한다.
  /// 이메일·이름은 서버가 쓰지 않아 요청하지 않는다.
  Future<({String identityToken, String authorizationCode})?> login() async {
    try {
      _log('시작');
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: const [],
      );
      final identityToken = credential.identityToken;
      _log('성공 (identityToken 있음: ${identityToken != null})');
      if (identityToken == null) {
        throw StateError('Apple identityToken이 없다.');
      }
      return (
        identityToken: identityToken,
        authorizationCode: credential.authorizationCode,
      );
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code == AuthorizationErrorCode.canceled) {
        _log('사용자 취소');
        return null;
      }
      _log('실패 (code: ${error.code.name}, message: ${error.message})');
      rethrow;
    }
  }

  /// 디버그 빌드에서만 찍는다. 토큰 값은 넣지 않는다.
  static void _log(String message) {
    if (kDebugMode) debugPrint('[AppleAuth] $message');
  }
}
