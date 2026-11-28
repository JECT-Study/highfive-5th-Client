/// 명세 없음: 티켓 서버 계약 전의 로컬 조회 모델이며 wire DTO가 아니다.
enum TicketApplicationChannel { online, onSite }

/// 명세 없음: 입금 상태와 취소 처리 단계는 독립적으로 보관한다.
enum TicketApplicationStatus { pending, confirmed, entered, cancelled }

enum TicketCancellationStatus {
  none,
  requested,
  refundRequired,
  paymentReview,
  completed,
}

/// 화면과 후속 티켓 작업이 공유하는, 이미 가려진 조회 결과.
/// 원본 이름·전화번호·계좌 정보는 이 모델에 들어오지 않는다.
class TicketApplicant {
  const TicketApplicant({
    required this.id,
    required this.concertId,
    required this.maskedLabel,
    required this.phoneSuffix,
    required this.depositorLabel,
    required this.quantity,
    required this.requestedAmount,
    required this.depositedAmount,
    required this.enteredCount,
    required this.bandId,
    required this.bandLabel,
    required this.requestedAt,
    required this.channel,
    required this.status,
    required this.cancellation,
  });

  // 명세 없음: id/concertId/bandId는 합성 데이터의 식별자다.
  final String id;
  final String concertId;
  final String bandId;
  // 명세 없음: 신원과 무관한 마스킹 표기와 네 자리 합성 접미사만 둔다.
  final String maskedLabel;
  final String phoneSuffix;
  // 명세 없음: 권한 없는 조회 결과에는 입금자 표기 자체가 없다.
  final String? depositorLabel;
  final String bandLabel;
  // 명세 없음: 원화 정수 금액, 신청 수량, 입장 인원은 서버 합의 전이다.
  final int quantity;
  final int requestedAmount;
  final int depositedAmount;
  final int enteredCount;
  // 명세 없음: 신청 시각·채널·상태·취소 단계는 시안 기반 로컬 필드다.
  final DateTime requestedAt;
  final TicketApplicationChannel channel;
  final TicketApplicationStatus status;
  final TicketCancellationStatus cancellation;

  TicketApplicant withConfirmedDeposit() => withApplicationState(
    status: TicketApplicationStatus.confirmed,
    cancellation: cancellation,
    depositedAmount: requestedAmount,
  );

  TicketApplicant withApplicationState({
    required TicketApplicationStatus status,
    required TicketCancellationStatus cancellation,
    required int depositedAmount,
  }) => TicketApplicant(
    id: id,
    concertId: concertId,
    maskedLabel: maskedLabel,
    phoneSuffix: phoneSuffix,
    depositorLabel: depositorLabel,
    quantity: quantity,
    requestedAmount: requestedAmount,
    depositedAmount: depositedAmount,
    enteredCount: enteredCount,
    bandId: bandId,
    bandLabel: bandLabel,
    requestedAt: requestedAt,
    channel: channel,
    status: status,
    cancellation: cancellation,
  );

  TicketApplicant withoutDepositor() => TicketApplicant(
    id: id,
    concertId: concertId,
    maskedLabel: maskedLabel,
    phoneSuffix: phoneSuffix,
    depositorLabel: null,
    quantity: quantity,
    requestedAmount: requestedAmount,
    depositedAmount: depositedAmount,
    enteredCount: enteredCount,
    bandId: bandId,
    bandLabel: bandLabel,
    requestedAt: requestedAt,
    channel: channel,
    status: status,
    cancellation: cancellation,
  );
}
