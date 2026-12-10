import 'account_restriction.dart';

/// 서버가 세션을 끝냈을 때 로그인 화면이 보여 줄 안내.
sealed class SessionNotice {
  const SessionNotice();
}

/// 같은 계정으로 다른 기기에서 로그인해 이 기기의 세션이 끝났다 (`AUTH_008`).
final class OtherDeviceLoginNotice extends SessionNotice {
  const OtherDeviceLoginNotice();
}

/// 이용이 제한된 계정이다 (`AUTH_010`). 로그인 화면 대신 제한 안내 화면을 보인다.
final class AccountRestrictedNotice extends SessionNotice {
  const AccountRestrictedNotice(this.restriction);

  final AccountRestriction restriction;
}
