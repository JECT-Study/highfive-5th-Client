import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/my_concerts_repository.dart';
import '../../models/my_concert.dart';
import '../providers/my_concerts_providers.dart';

/// 진행 중·지난 공연은 서버가 나눈 순서대로 각각 페이지를 읽는다.
final myConcertsViewModelProvider = AsyncNotifierProvider.autoDispose
    .family<MyConcertsViewModel, MyConcertsState, MyConcertType>(
      MyConcertsViewModel.new,
      retry: (_, _) => null,
      dependencies: [myConcertsRepositoryProvider],
    );

class MyConcertsState {
  const MyConcertsState({
    this.items = const [],
    this.page = 0,
    this.hasNext = false,
    this.more = const AsyncData(null),
  });

  final List<MyConcert> items;
  final int page;
  final bool hasNext;
  final AsyncValue<void> more;

  MyConcertsState withMore(AsyncValue<void> more) =>
      MyConcertsState(items: items, page: page, hasNext: hasNext, more: more);

  MyConcertsState append(MyConcertPage result) {
    final ids = {for (final concert in items) concert.concertId};
    return MyConcertsState(
      items: List.unmodifiable([
        ...items,
        for (final concert in result.items)
          if (ids.add(concert.concertId)) concert,
      ]),
      page: page + 1,
      hasNext: result.hasNext,
    );
  }
}

class MyConcertsViewModel extends AsyncNotifier<MyConcertsState> {
  MyConcertsViewModel(this.type);

  final MyConcertType type;

  @override
  Future<MyConcertsState> build() async {
    final repository = ref.watch(myConcertsRepositoryProvider);
    final result = await repository.fetchPage(type, page: 1);
    return const MyConcertsState().append(result);
  }

  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (state.isLoading ||
        current == null ||
        !current.hasNext ||
        current.more.isLoading) {
      return;
    }
    final request = ref;
    final repository = request.read(myConcertsRepositoryProvider);
    state = AsyncData(current.withMore(const AsyncLoading()));
    try {
      final result = await repository.fetchPage(type, page: current.page + 1);
      if (request.mounted) state = AsyncData(current.append(result));
    } catch (error, stack) {
      if (request.mounted) {
        state = AsyncData(current.withMore(AsyncError(error, stack)));
      }
    }
  }
}
