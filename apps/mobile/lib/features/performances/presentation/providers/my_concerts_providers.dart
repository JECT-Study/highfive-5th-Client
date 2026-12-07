import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../data/repositories/my_concerts_repository.dart';

/// 현재 세션의 내 공연 목록 저장소. 공연 목업에서는 세션 전용 저장소를 주입한다.
final myConcertsRepositoryProvider = Provider<MyConcertsRepository>(
  (ref) => getIt<MyConcertsRepository>(),
  dependencies: const [],
);

/// D-day 표시와 한국 자정 재조회에 사용하는 시각.
final myConcertsClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
  dependencies: const [],
);
