import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../data/repositories/concert_management_repository.dart';

final concertManagementRepositoryProvider =
    Provider<ConcertManagementRepository>(
      (ref) => getIt<ConcertManagementRepository>(),
      dependencies: const [],
    );

/// 공연 기능 밖의 라인업·셋리스트 갱신은 앱 조합 계층에서 연결한다.
final concertLineupRefreshProvider = Provider<void Function(int, int?)>(
  (ref) => (_, _) {},
  dependencies: const [],
);
