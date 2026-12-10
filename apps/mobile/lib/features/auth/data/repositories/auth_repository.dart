import '../../../../core/error/app_exception.dart';
import '../../models/account_restriction.dart';
import '../../models/login_cancelled.dart';
import '../../models/login_failure.dart';
import '../../models/session.dart';
import '../../models/social_provider.dart';
import '../services/apple_auth_service.dart';
import '../services/auth_service.dart';
import '../services/google_auth_service.dart';
import '../services/kakao_auth_service.dart';

/// 로그인해서 세션을 받는다. 저장은 `SessionRepository`가 한다.
///
/// 제공자 SDK로 로그인해 받은 토큰을 서버에 보내 우리 세션으로 바꾼다.
/// 사용자가 SDK 화면에서 취소하면 [LoginCancelled], 서버가 거절하면 [LoginFailure]를 던진다.
class AuthRepository {
  AuthRepository(this._service, this._kakao, this._google, this._apple);

  final AuthService _service;
  final KakaoAuthService _kakao;
  final GoogleAuthService _google;
  final AppleAuthService _apple;

  Future<Session> login(SocialProvider provider) async {
    final (
      String? providerToken,
      String? authorizationCode,
    ) = switch (provider) {
      SocialProvider.kakao => (await _kakao.login(), null),
      SocialProvider.google => (await _google.login(), null),
      SocialProvider.apple => switch (await _apple.login()) {
        null => (null, null),
        final apple => (apple.identityToken, apple.authorizationCode),
      },
    };
    if (providerToken == null) throw const LoginCancelled();
    try {
      final response = await _service.login(
        provider.name,
        providerToken: providerToken,
        authorizationCode: authorizationCode,
      );
      // 서버는 어떤 계정으로 들어왔는지 돌려주지 않아, 누른 버튼을 세션에 담는다.
      return response.toModel().copyWith(provider: provider);
    } on AppException catch (error) {
      throw LoginFailure(_reasonOf(error), error, switch (error) {
        ApiException(code: 'AUTH_010', :final data) =>
          AccountRestriction.fromData(data),
        _ => null,
      });
    }
  }

  /// 서버 로그아웃. 실패하면 `AppException`을 그대로 던진다 (부르는 쪽이 무시할지 정한다).
  Future<void> logout() => _service.logout();

  /// 서버 오류 코드 → 실패 이유 (docs/api/auth-login.md "에러").
  static LoginFailureReason _reasonOf(AppException error) => switch (error) {
    NetworkException() => LoginFailureReason.network,
    ApiException(code: 'AUTH_006') => LoginFailureReason.socialAuthFailed,
    ApiException(code: 'USER_004') => LoginFailureReason.withdrawn,
    ApiException(code: 'AUTH_010') => LoginFailureReason.restricted,
    ApiException() || UnknownApiException() => LoginFailureReason.unknown,
  };
}
