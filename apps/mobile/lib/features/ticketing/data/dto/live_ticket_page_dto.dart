import '../../models/live_ticket_page.dart';
import '../../models/ticket_sales_status.dart';

const _koreaOffset = Duration(hours: 9);

/// 서버는 Asia/Seoul의 LocalDateTime을 준다. 기기 시간대로 파싱하지 않는다.
DateTime _instant(String value) => DateTime.parse('$value+09:00').toUtc();

String? _optional(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

/// 유료 티켓의 계좌만 읽는다. 하나라도 비었거나 형식이 다르면 계좌만 비운다.
LiveTicketAccount? _account(Object? raw) {
  if (raw is! Map) return null;
  String? field(String key) {
    final value = raw[key];
    return value is String ? _optional(value) : null;
  }

  final bankName = field('bankName');
  final accountNumber = field('accountNumber');
  final accountHolder = field('accountHolder');
  if (bankName == null || accountNumber == null || accountHolder == null) {
    return null;
  }
  return LiveTicketAccount(
    bankName: bankName,
    accountNumber: accountNumber,
    accountHolder: accountHolder,
  );
}

Map<String, Object?> ticketPageRequest(LiveTicketPageDraft draft) {
  final deadline = draft.cancelDeadline?.toUtc().add(_koreaOffset);
  return {
    'price': draft.price,
    'salesLimit': draft.salesLimit,
    'cancelDeadline': deadline?.toIso8601String().replaceFirst('Z', ''),
    'bankName': draft.bankName.trim(),
    'accountNumber': draft.accountNumber.trim(),
    'accountHolder': draft.accountHolder.trim(),
    'contactPhone': _optional(draft.contactPhone),
    'contactLink': _optional(draft.contactLink),
    'intro': _optional(draft.intro),
    'notice': _optional(draft.notice),
    'policyConfirmed': draft.policyConfirmed,
  };
}

LiveTicketPage ticketPageFromJson(Map<String, dynamic> data) {
  try {
    final owner = data['accountOwner'] as Map<String, dynamic>?;
    final concert = data['concert'] as Map<String, dynamic>?;
    final id = data['ticketPageId'] as int;
    final slug = data['slug'] as String;
    final price = data['price'] as int?;
    if (id <= 0 || slug.trim().isEmpty || data['free'] != (price == null)) {
      throw const FormatException('티켓 식별자 또는 가격을 확인할 수 없습니다.');
    }
    return LiveTicketPage(
      ticketPageId: id,
      concertTitle: _optional(concert?['title'] as String?),
      slug: slug,
      status: switch (data['status']) {
        'SELLING' => TicketSalesStatus.open,
        'PAUSED' => TicketSalesStatus.paused,
        'CLOSED' => TicketSalesStatus.closed,
        _ => throw const FormatException('알 수 없는 티켓 판매 상태입니다.'),
      },
      price: price,
      salesLimit: data['salesLimit'] as int,
      appliedCount: data['appliedCount'] as int,
      paidCount: data['paidCount'] as int,
      remainingCount: data['remainingCount'] as int,
      canManage: data['canManage'] as bool,
      autoClosesAt: _instant(data['autoClosesAt'] as String),
      cancelDeadline: _instant(data['cancelDeadline'] as String),
      intro: data['intro'] as String?,
      notice: data['notice'] as String?,
      account: price == null ? null : _account(data['account']),
      accountOwner: owner == null
          ? null
          : LiveTicketOwner(
              userId: owner['userId'] as int,
              nickname: owner['nickname'] as String?,
              bandNames: List<String>.from(owner['bandNames'] as List),
            ),
    );
  } on TypeError {
    throw const FormatException('티켓 조회 응답 형식이 올바르지 않습니다.');
  } on FormatException {
    throw const FormatException('티켓 조회 응답 형식이 올바르지 않습니다.');
  }
}
