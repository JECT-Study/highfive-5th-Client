import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/synthetic_entry_repository.dart';

/// dev 라우트가 이 Provider의 유일한 앱 진입점이다. 화면을 닫으면 원장도 폐기한다.
/// 고정 UTC 시계는 캡처와 재현용이며 실제 공연/서버 시각이 아니다.
final entryRepositoryProvider = Provider.autoDispose<SyntheticEntryRepository>(
  createEntryRepository,
  dependencies: const [],
);

SyntheticEntryRepository createEntryRepository(Ref ref) {
  final repository = SyntheticEntryRepository(
    clock: () => DateTime.utc(2026, 11, 28, 9, 30),
  );
  ref.onDispose(repository.dispose);
  return repository;
}
