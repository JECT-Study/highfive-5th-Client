import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_applicant.dart';
import 'package:highfive/features/ticketing/models/ticket_entry_preview.dart';

TicketApplicant _applicant(
  TicketApplicationStatus status,
  TicketCancellationStatus cancellation,
  int enteredCount,
) => TicketApplicant(
  id: 'demo-entry',
  concertId: 'demo-concert',
  maskedLabel: '관객 견본**',
  phoneSuffix: '9000',
  depositorLabel: '입금 견본**',
  quantity: 2,
  requestedAmount: 30000,
  depositedAmount: 30000,
  enteredCount: enteredCount,
  bandId: 'demo-band-a',
  bandLabel: '예시 밴드 A',
  requestedAt: DateTime(2026, 11, 5),
  channel: TicketApplicationChannel.online,
  status: status,
  cancellation: cancellation,
);

void main() {
  for (final cancellation in TicketCancellationStatus.values) {
    test('입금 확인 상태라도 취소 단계 $cancellation에 따라 QR 자격을 제한한다', () {
      final preview = TicketEntryPreview.fromApplicant(
        _applicant(TicketApplicationStatus.confirmed, cancellation, 0),
      );

      expect(preview.qrEligible, cancellation == TicketCancellationStatus.none);
      expect(preview.remainingCount, 2);
    });
  }

  test('정원 전체가 입장한 신청은 QR 비활성이고 잔여 인원은 0이다', () {
    final preview = TicketEntryPreview.fromApplicant(
      _applicant(
        TicketApplicationStatus.entered,
        TicketCancellationStatus.none,
        2,
      ),
    );

    expect(preview.qrEligible, isFalse);
    expect(preview.remainingCount, 0);
  });

  test('확인 행과 대기 행에서 만든 조회 값은 서로 다른 QR 자격을 가진다', () {
    final oldSnapshot = TicketEntryPreview.fromApplicant(
      _applicant(
        TicketApplicationStatus.confirmed,
        TicketCancellationStatus.none,
        0,
      ),
    );
    final current = TicketEntryPreview.fromApplicant(
      _applicant(
        TicketApplicationStatus.pending,
        TicketCancellationStatus.none,
        0,
      ),
    );

    expect(oldSnapshot.qrEligible, isTrue);
    expect(current.qrEligible, isFalse);
    expect(current.status, TicketApplicationStatus.pending);
  });
}
