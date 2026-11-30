import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/ticket_sales_repository.dart';
import '../../models/ticket_role.dart';
import '../../models/ticket_sales_status.dart';
import '../../models/ticket_schedule.dart';
import '../../models/ticket_settings.dart';
import '../providers/ticket_page_providers.dart';
import '../providers/ticket_settings_providers.dart';

// 명세 없음: 저장된 설정에서 가져온 일정과 현재 preview actor를 함께 묶는다.
typedef TicketSalesScope = ({
  TicketPageScope actor,
  TicketScheduleSource source,
});

final ticketSalesRepositoryProvider = Provider<TicketSalesRepository>((ref) {
  // 경로 재진입은 유지하되 페이지 저장소와 다른 로그인 세션을 공유하지 않는다.
  ref.watch(ticketPageRepositoryProvider);
  final repository = TicketSalesRepository(
    now: ref.watch(ticketSettingsClockProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
}, dependencies: [ticketPageRepositoryProvider, ticketSettingsClockProvider]);

final ticketSalesProvider = NotifierProvider.autoDispose
    .family<TicketSalesViewModel, TicketSalesStatus?, TicketSalesScope>(
      TicketSalesViewModel.new,
      dependencies: [ticketSalesRepositoryProvider],
    );

class TicketSalesViewModel extends Notifier<TicketSalesStatus?> {
  TicketSalesViewModel(this.scope);

  final TicketSalesScope scope;
  Timer? _timer;

  @override
  TicketSalesStatus? build() {
    final repository = ref.watch(ticketSalesRepositoryProvider);
    ref.onDispose(() => _timer?.cancel());
    return _read(repository);
  }

  TicketSchedule? _schedule() {
    try {
      return scope.source.readSchedule();
    } on TicketSettingsFailure catch (failure) {
      if (!failure.denied) rethrow;
      return null;
    }
  }

  bool get canManage => _schedule() != null;

  TicketSalesStatus? _read(TicketSalesRepository repository) {
    _timer?.cancel();
    final schedule = _schedule();
    if (schedule == null) return null;
    final current = repository.read(scope.actor, schedule);
    if (current != TicketSalesStatus.closed) {
      _timer = Timer(
        TicketSalesRepository.cutoff(schedule).difference(repository.now()),
        refresh,
      );
    }
    return current;
  }

  void refresh() => state = _read(ref.read(ticketSalesRepositoryProvider));

  void change(TicketSalesAction action) {
    final schedule = _schedule();
    if (schedule == null) return;
    final repository = ref.read(ticketSalesRepositoryProvider);
    repository.change(scope.actor, schedule, action);
    state = _read(repository);
  }
}
