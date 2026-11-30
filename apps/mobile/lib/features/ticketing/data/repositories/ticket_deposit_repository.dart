import '../../models/ticket_entry_preview.dart';
import '../../models/ticket_roster_scope.dart';

/// 명세 없음: 서버 입금 API가 없어 합성 프리뷰에서만 쓰는 명령 경계다.
abstract interface class TicketDepositRepository {
  /// 행 상태 변경만 알린다. 담당자 변경과 달리 검색·팀·상태 조건을 유지한다.
  Stream<String> get rowChanges;

  Future<void> confirmDeposit(TicketRosterScope scope, String applicationId);

  /// 모든 ID의 공연·권한·채널·상태·취소 단계를 먼저 검사하고 한 번에 반영한다.
  Future<void> confirmDeposits(
    TicketRosterScope scope,
    Set<String> applicationIds,
  );

  /// 읽기 전용 후속 입장 seam. 매번 최신 행과 권한을 재조회한다.
  /// 반환 snapshot을 스캔·입장 권한 증명으로 재사용할 수 없다.
  Future<List<TicketEntryPreview>> loadEntryPreview(TicketRosterScope scope);
}
