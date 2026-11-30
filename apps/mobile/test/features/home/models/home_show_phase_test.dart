import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/home/models/home_show_phase.dart';

void main() {
  test('판매 시작과 KST 자정은 주입된 UTC 시각으로 전환한다', () {
    final sales = DateTime.utc(2026, 11, 20);
    final show = DateTime.utc(2026, 11, 28, 10);
    for (final sample in [
      (
        now: sales.subtract(const Duration(microseconds: 1)),
        open: true,
        phase: HomeShowPhase.beforeSales,
      ),
      (now: sales, open: true, phase: HomeShowPhase.selling),
      (
        now: DateTime.utc(2026, 11, 27, 14, 59, 59),
        open: true,
        phase: HomeShowPhase.selling,
      ),
      (
        now: DateTime.utc(2026, 11, 27, 15),
        open: true,
        phase: HomeShowPhase.dayOpen,
      ),
      (
        now: DateTime.utc(2026, 11, 27, 15),
        open: false,
        phase: HomeShowPhase.dayClosed,
      ),
      (
        now: DateTime.utc(2026, 11, 28, 15),
        open: true,
        phase: HomeShowPhase.dayClosed,
      ),
    ]) {
      expect(
        HomeShowPhase.at(
          now: sample.now,
          salesStart: sales,
          showStart: show,
          onsiteOpen: sample.open,
        ),
        sample.phase,
      );
    }
  });
}
