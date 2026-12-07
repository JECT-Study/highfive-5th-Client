import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../models/live_ticket_page.dart';
import '../providers/live_ticket_page_providers.dart';

final liveTicketPageProvider = AsyncNotifierProvider.autoDispose
    .family<LiveTicketPageViewModel, LiveTicketPage?, int>(
      LiveTicketPageViewModel.new,
      dependencies: [liveTicketPageRepositoryProvider],
      retry: (_, _) => null,
    );

class LiveTicketPageViewModel extends AsyncNotifier<LiveTicketPage?> {
  LiveTicketPageViewModel(this.concertId);
  final int concertId;
  bool _submitting = false;
  bool _creationForbidden = false;

  @override
  Future<LiveTicketPage?> build() {
    _submitting = false;
    _creationForbidden = false;
    return ref.watch(liveTicketPageRepositoryProvider).fetch(concertId);
  }

  /// 미개설을 확인했을 때만 한 번 보낸다. 생성 후 재시도는 조회부터 한다.
  Future<bool> create(
    LiveTicketPageDraft draft, {
    required bool isHostLeader,
  }) async {
    if (!isHostLeader ||
        _submitting ||
        _creationForbidden ||
        state is! AsyncData<LiveTicketPage?> ||
        state.isLoading ||
        state.value != null) {
      return false;
    }
    final operation = ref;
    final repository = operation.read(liveTicketPageRepositoryProvider);
    final link = operation.keepAlive();
    _submitting = true;
    try {
      await repository.create(concertId, draft);
      if (!operation.mounted) return false;
      state = const AsyncLoading();
      final result = await AsyncValue.guard(() async {
        final page = await repository.fetch(concertId);
        if (page == null) {
          throw const FormatException('생성된 티켓을 다시 조회해 주세요.');
        }
        return page;
      });
      if (!operation.mounted) return false;
      state = result;
      return true;
    } catch (error, stack) {
      if (!operation.mounted) return false;
      // 생성 권한과 조회 권한은 다르다. 생성 거절은 폼에 전달한다.
      if (error is ApiException &&
          error.statusCode == 403 &&
          error.code == 'AUTH_005') {
        _creationForbidden = true;
      } else if (error is! ApiException || error.statusCode != 400) {
        state = AsyncError(error, stack);
      }
      rethrow;
    } finally {
      if (operation.mounted) _submitting = false;
      link.close();
    }
  }
}
