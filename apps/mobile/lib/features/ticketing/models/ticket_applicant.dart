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

/// 읽기 전용 표시 투영. 저장소의 식별 필드 삭제 권한을 전달하지 않는다.
class TicketApplicant {
  factory TicketApplicant({
    required String id,
    required String concertId,
    required String maskedLabel,
    required String phoneSuffix,
    required String? depositorLabel,
    required int quantity,
    required int requestedAmount,
    required int depositedAmount,
    required int enteredCount,
    required String bandId,
    required String bandLabel,
    required DateTime requestedAt,
    required TicketApplicationChannel channel,
    required TicketApplicationStatus status,
    required TicketCancellationStatus cancellation,
  }) => TicketApplicant._(
    maskedLabel,
    phoneSuffix,
    depositorLabel,
    id: id,
    concertId: concertId,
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

  TicketApplicant._(
    this._maskedLabel,
    this._phoneSuffix,
    this._depositorLabel, {
    required this.id,
    required this.concertId,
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

  // 명세 없음: 합성 ID·수량·원화·팀·시각·처리 상태이며 서버 DTO가 아니다.
  final String id;
  final String concertId;
  final String bandId;
  final String bandLabel;
  final int quantity;
  final int requestedAmount;
  final int depositedAmount;
  final int enteredCount;
  final DateTime requestedAt;
  final TicketApplicationChannel channel;
  final TicketApplicationStatus status;
  final TicketCancellationStatus cancellation;
  final String _maskedLabel;
  final String _phoneSuffix;
  final String? _depositorLabel;
  bool Function()? _canRead;
  bool Function()? _canReadDepositor;
  String Function()? _readMaskedLabel;
  String Function()? _readPhoneSuffix;
  String? Function()? _readDepositorLabel;

  bool get isReadable => _canRead?.call() ?? true;
  String get maskedLabel =>
      isReadable ? _readMaskedLabel?.call() ?? _maskedLabel : '';
  String get phoneSuffix =>
      isReadable ? _readPhoneSuffix?.call() ?? _phoneSuffix : '';
  String? get depositorLabel =>
      isReadable && (_canReadDepositor?.call() ?? true)
      ? _readDepositorLabel?.call() ?? _depositorLabel
      : null;

  TicketApplicant withConfirmedDeposit() => withApplicationState(
    status: TicketApplicationStatus.confirmed,
    cancellation: cancellation,
    depositedAmount: requestedAmount,
  );

  TicketApplicant withApplicationState({
    required TicketApplicationStatus status,
    required TicketCancellationStatus cancellation,
    required int depositedAmount,
  }) {
    final copy = TicketApplicant(
      id: id,
      concertId: concertId,
      maskedLabel: _canRead == null ? _maskedLabel : '',
      phoneSuffix: _canRead == null ? _phoneSuffix : '',
      depositorLabel: _canRead == null ? _depositorLabel : null,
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
    if (_canRead == null) {
      return copy;
    }
    return copy.project(
      canRead: () => isReadable,
      canReadDepositor: () => true,
      readMaskedLabel: () => maskedLabel,
      readPhoneSuffix: () => phoneSuffix,
      readDepositorLabel: () => depositorLabel,
    );
  }

  TicketApplicant project({
    required bool Function() canRead,
    required bool Function() canReadDepositor,
    String Function()? readMaskedLabel,
    String Function()? readPhoneSuffix,
    String? Function()? readDepositorLabel,
  }) =>
      TicketApplicant(
          id: id,
          concertId: concertId,
          maskedLabel: '',
          phoneSuffix: '',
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
        )
        .._canRead = (() => canRead() && isReadable)
        .._canReadDepositor = canReadDepositor
        .._readMaskedLabel = readMaskedLabel ?? (() => maskedLabel)
        .._readPhoneSuffix = readPhoneSuffix ?? (() => phoneSuffix)
        .._readDepositorLabel = readDepositorLabel ?? (() => depositorLabel);

  TicketApplicant withoutDepositor() =>
      project(canRead: () => isReadable, canReadDepositor: () => false);
}
