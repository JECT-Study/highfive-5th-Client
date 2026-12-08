import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../data/repositories/live_ticket_page_repository.dart';

/// 세션 스코프가 바뀌면 폼과 진행 중인 명령이 이전 세션에서 분리된다.
final liveTicketSessionProvider = Provider<Object?>(
  (ref) => null,
  dependencies: const [],
);

final liveTicketPageRepositoryProvider = Provider<LiveTicketPageRepository>((
  ref,
) {
  ref.watch(liveTicketSessionProvider);
  return getIt<LiveTicketPageRepository>();
}, dependencies: [liveTicketSessionProvider]);
