import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/auth/models/account_restriction.dart';

void main() {
  test('서버 data의 사유·끝나는 시각·문의 이메일을 읽는다', () {
    final restriction = AccountRestriction.fromData({
      'reason': ' 욕설, 괴롭힘 ',
      'restrictedUntil': '2099-12-10T23:59:59',
      'contactEmail': 'ops@example.com',
    });

    expect(restriction.reason, '욕설, 괴롭힘');
    expect(restriction.until, DateTime(2099, 12, 10, 23, 59, 59));
    expect(restriction.contactEmail, 'ops@example.com');
  });

  test('영구 제한이면 끝나는 시각이 없고, 빠진 사유는 서버 기본 사유로 채운다', () {
    for (final data in <Object?>[
      {'reason': '', 'restrictedUntil': null},
      null,
      '형식이 다른 값',
    ]) {
      final restriction = AccountRestriction.fromData(data);

      expect(
        restriction.reason,
        AccountRestriction.defaultReason,
        reason: '$data',
      );
      expect(restriction.until, isNull, reason: '$data');
      expect(restriction.contactEmail, isNull, reason: '$data');
    }
  });
}
