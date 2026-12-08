import 'dart:convert';

import 'package:freezed_annotation/freezed_annotation.dart';

import 'next_step.dart';
import 'social_provider.dart';

part 'session.freezed.dart';

/// 로그인 세션. 토큰이 로그에 찍히지 않게 toString을 만들지 않는다.
@Freezed(toStringOverride: false)
abstract class Session with _$Session {
  const factory Session({
    required String accessToken,
    String? refreshToken,

    /// 로그인 뒤 거쳐야 할 화면 (서버 `nextStep`). 라우터가 이것으로 약관 동의 등을 고른다.
    /// 로그인·약관 동의 응답에서만 받는다. 모르면 홈.
    @Default(NextStep.home) NextStep nextStep,

    /// 어떤 소셜 계정으로 로그인했는지. 설정의 "로그인 계정" 줄에 보인다.
    /// 서버(`/users/me`)가 알려 주지 않아 로그인할 때 앱이 기억한다. 예전 버전에서 저장된 세션이면 null.
    SocialProvider? provider,
  }) = _Session;
}

extension SessionIdentity on Session {
  /// 서버가 발급한 액세스 토큰의 사용자 ID. 화면의 발신자 표시에만 쓴다.
  String? get userId {
    final parts = accessToken.split('.');
    if (parts.length != 3) return null;
    try {
      final bytes = base64Url.decode(base64Url.normalize(parts[1]));
      final claims = jsonDecode(utf8.decode(bytes));
      if (claims case {'type': 'ACCESS', 'sub': final String subject}) {
        final id = int.tryParse(subject);
        if (id != null && id > 0) return id.toString();
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
