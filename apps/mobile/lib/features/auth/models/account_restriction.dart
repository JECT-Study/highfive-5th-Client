/// 운영 정책으로 이용이 제한된 계정 (`AUTH_010` 응답의 `data`, docs/api/auth-login.md).
class AccountRestriction {
  const AccountRestriction({
    required this.reason,
    this.until,
    this.contactEmail,
  });

  /// 오류 응답의 `data`를 읽는다. 값이 빠져도 안내 화면은 띄울 수 있게 사유는 서버 기본값으로 채운다.
  factory AccountRestriction.fromData(Object? data) {
    final fields = data is Map<String, Object?>
        ? data
        : const <String, Object?>{};
    String? text(String key) => switch (fields[key]) {
      final String value when value.trim().isNotEmpty => value.trim(),
      _ => null,
    };
    return AccountRestriction(
      reason: text('reason') ?? defaultReason,
      until: DateTime.tryParse(text('restrictedUntil') ?? ''),
      contactEmail: text('contactEmail'),
    );
  }

  /// 서버가 사유를 비워 보낼 때 쓰는 기본 사유와 같다.
  static const defaultReason = '운영 정책 위반';

  final String reason;

  /// 제한이 끝나는 시각. 서버는 시간대 없는 한국 시각을 보낸다. null이면 끝나는 날이 정해지지 않았다.
  final DateTime? until;

  /// 이의 신청을 받을 운영자 이메일. 없으면 화면이 앱의 운영자 이메일을 쓴다.
  final String? contactEmail;
}
