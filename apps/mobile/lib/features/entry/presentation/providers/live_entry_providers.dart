import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../data/repositories/live_entry_repository.dart';

final liveEntrySessionProvider = Provider<Object?>(
  (ref) => null,
  dependencies: const [],
);

final liveEntryRepositoryProvider = Provider<LiveEntryRepository>((ref) {
  ref.watch(liveEntrySessionProvider);
  return getIt<LiveEntryRepository>();
}, dependencies: [liveEntrySessionProvider]);
