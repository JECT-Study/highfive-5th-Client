import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../data/repositories/live_ticket_sales_repository.dart';
import '../../models/live_account_owner_candidates.dart';
import '../../models/live_ticket_page.dart';
import '../../models/ticket_sales_status.dart';
import '../providers/live_ticket_sales_providers.dart';
import 'live_ticket_page_view_model.dart';

final liveOwnerCandidatesProvider = FutureProvider.autoDispose
    .family<LiveAccountOwnerCandidates, int>(
      (ref, concertId) {
        final page = ref.watch(liveTicketPageProvider(concertId));
        if (page.isLoading || page.asData?.value?.canManage != true) {
          throw const ApiException(statusCode: 403, code: 'AUTH_005');
        }
        return ref
            .watch(liveTicketSalesRepositoryProvider)
            .candidates(concertId);
      },
      dependencies: [liveTicketSalesRepositoryProvider, liveTicketPageProvider],
      retry: (_, _) => null,
    );

final liveTicketSalesProvider = NotifierProvider.autoDispose
    .family<LiveTicketSalesViewModel, AsyncValue<void>, int>(
      LiveTicketSalesViewModel.new,
      dependencies: [
        liveTicketSalesRepositoryProvider,
        liveTicketPageProvider,
        liveOwnerCandidatesProvider,
      ],
    );

class LiveTicketSalesViewModel extends Notifier<AsyncValue<void>> {
  LiveTicketSalesViewModel(this.concertId);

  final int concertId;

  @override
  AsyncValue<void> build() {
    ref.watch(liveTicketSalesRepositoryProvider);
    return const AsyncData(null);
  }

  Future<bool> change(LiveTicketPage page, TicketSalesAction action) {
    final allowed = switch (action) {
      TicketSalesAction.pause => page.status == TicketSalesStatus.open,
      TicketSalesAction.resume => page.status == TicketSalesStatus.paused,
      TicketSalesAction.close => page.status != TicketSalesStatus.closed,
    };
    if (!allowed) return Future.value(false);
    return _submit(
      page,
      (repository) => repository.changeSales(concertId, action),
    );
  }

  Future<bool> recreate(LiveTicketPage page, LiveTicketPageDraft draft) {
    if (page.status != TicketSalesStatus.closed) return Future.value(false);
    return _submit(page, (repository) => repository.recreate(concertId, draft));
  }

  Future<bool> changeOwner(LiveTicketPage page, int userId) {
    final choices = ref.read(liveOwnerCandidatesProvider(concertId));
    final snapshot = choices.asData?.value;
    if (choices.isLoading ||
        snapshot == null ||
        snapshot.currentOwnerUserId == userId ||
        !snapshot.bands.any(
          (band) => band.members.any((member) => member.id == userId),
        )) {
      return Future.value(false);
    }
    return _submit(
      page,
      (repository) => repository.changeOwner(concertId, userId),
    );
  }

  Future<bool> _submit(
    LiveTicketPage expected,
    Future<void> Function(LiveTicketSalesRepository) send,
  ) async {
    final pageProvider = liveTicketPageProvider(concertId);
    final current = ref.read(pageProvider);
    if (state.isLoading ||
        current.isLoading ||
        !expected.canManage ||
        !identical(expected, current.asData?.value)) {
      return false;
    }

    final operation = ref;
    final hold = operation.keepAlive();
    final repository = operation.read(liveTicketSalesRepositoryProvider);
    state = const AsyncLoading();
    try {
      // 마감이나 재생성은 응답이 끊겨도 적용됐을 수 있다. 쓰기를 다시 보내지 않고 조회한다.
      final result = await AsyncValue.guard(() => send(repository));
      if (!operation.mounted) return false;
      final reloaded = await AsyncValue.guard(
        () => operation.refresh(pageProvider.future),
      );
      if (!operation.mounted) return false;
      if (result case AsyncError(:final error, :final stackTrace)) {
        state = AsyncError(error, stackTrace);
        return false;
      }
      if (reloaded case AsyncError(:final error, :final stackTrace)) {
        state = AsyncError(error, stackTrace);
      } else {
        state = const AsyncData(null);
      }
      return true;
    } finally {
      hold.close();
    }
  }
}
