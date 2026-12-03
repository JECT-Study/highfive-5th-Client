import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../data/repositories/account_repository.dart';

/// 탈퇴 확인·탈퇴 저장소. 구현은 `app/di.dart`가 등록한다.
final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => getIt<AccountRepository>(),
  dependencies: const [],
);
