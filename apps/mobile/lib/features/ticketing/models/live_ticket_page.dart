import 'ticket_sales_status.dart';

/// 공연의 티켓 관리 탭에서 서버가 확인한 판매 정보.
class LiveTicketPage {
  const LiveTicketPage({
    required this.ticketPageId,
    required this.slug,
    required this.status,
    required this.price,
    required this.salesLimit,
    required this.appliedCount,
    required this.paidCount,
    required this.remainingCount,
    required this.canManage,
    required this.autoClosesAt,
    required this.cancelDeadline,
    this.concertTitle,
    this.intro,
    this.notice,
    this.accountOwner,
    this.account,
  });

  final int ticketPageId;
  final String slug;
  final TicketSalesStatus status;
  final int? price;
  final int salesLimit;
  final int appliedCount;
  final int paidCount;
  final int remainingCount;
  final bool canManage;
  final DateTime autoClosesAt;
  final DateTime cancelDeadline;
  final String? intro;
  final String? notice;
  final LiveTicketOwner? accountOwner;

  /// 서버가 준 유료 티켓의 입금 계좌. 무료이거나 값이 불완전하면 null.
  final LiveTicketAccount? account;

  /// 개설 후에 공연을 수정해도 관객 웹에는 개설 당시 제목이 표시된다.
  final String? concertTitle;
}

/// 관객이 입금할 계좌. 입금 확인 담당자(accountOwner)와 다른 값이다.
class LiveTicketAccount {
  const LiveTicketAccount({
    required this.bankName,
    required this.accountNumber,
    required this.accountHolder,
  });

  final String bankName;
  final String accountNumber;
  final String accountHolder;
}

class LiveTicketOwner {
  const LiveTicketOwner({
    required this.userId,
    required this.nickname,
    required this.bandNames,
  });

  final int userId;
  final String? nickname;
  final List<String> bandNames;
}

/// 생성 시에만 쓰는 폼 값. 계좌·연락처를 기기 저장소에 보관하지 않는다.
class LiveTicketPageDraft {
  const LiveTicketPageDraft({
    this.price,
    required this.salesLimit,
    this.cancelDeadline,
    required this.bankName,
    required this.accountNumber,
    required this.accountHolder,
    this.contactPhone,
    this.contactLink,
    this.intro,
    this.notice,
    required this.policyConfirmed,
  });

  final int? price;
  final int salesLimit;

  /// 관객에게 안내할 절대 시각. null이면 서버가 공연 시작 시각을 적용한다.
  final DateTime? cancelDeadline;
  final String bankName;
  final String accountNumber;
  final String accountHolder;
  final String? contactPhone;
  final String? contactLink;
  final String? intro;
  final String? notice;
  final bool policyConfirmed;
}
