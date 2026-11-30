enum TicketReversalFailureReason { denied, missing, invalidTransition }

class TicketReversalFailure implements Exception {
  const TicketReversalFailure(this.reason);

  final TicketReversalFailureReason reason;
}

/// 명세 없음: 합성 알림 보관함이다. 실제 푸시/채팅 전송은 하지 않는다.
class TicketCancellationNotice {
  TicketCancellationNotice({
    required this.applicationId,
    required Set<String> recipientIds,
  }) : recipientIds = Set.unmodifiable(recipientIds);

  final String applicationId;
  final Set<String> recipientIds;
}

class TicketReversalSnapshot {
  TicketReversalSnapshot({
    required this.consumedQuantity,
    required List<TicketCancellationNotice> outbox,
  }) : outbox = List.unmodifiable(outbox);

  /// 명세 없음: confirmed/entered만 수량을 소비하는 로컬 가정.
  /// 별도 복구 누적 카운터 없이 현재 행에서 계산해 중복 복구를 막는다.
  final int consumedQuantity;
  final List<TicketCancellationNotice> outbox;
}
