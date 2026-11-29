import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../data/repositories/my_concerts_repository.dart';

/// 기본 앱에서는 목록 미연동을 알린다. 테스트에서만 샘플 상세와 목록을 함께 주입한다.
final myConcertsRepositoryProvider = Provider<MyConcertsRepository>(
  (ref) => getIt<MyConcertsRepository>(),
  dependencies: const [],
);

/// 진행 중·지난 공연을 나눌 때 쓰는 지금 시각. 테스트는 overrides로 고정한다.
final myConcertsClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
  dependencies: const [],
);
