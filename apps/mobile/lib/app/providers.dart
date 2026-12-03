import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/di/locator.dart';
import '../features/auth/presentation/view_models/session_view_model.dart';
import '../features/performances/data/repositories/concert_management_repository.dart';
import '../features/schedules/data/repositories/schedule_repository.dart';
import 'env.dart';

/// 앱 전역에서 쓰는 연결 Provider. 기능별 연결 Provider는
/// `features/<feature>/presentation/providers/`에 둔다.
///
/// View·ViewModel은 getIt 대신 연결 Provider를 watch/read 한다.
/// 테스트는 `ProviderScope(overrides: [...])`로 바꿔 끼우고 전역 getIt 등록에 기대지 않는다.
final appEnvProvider = Provider<AppEnv>((ref) => getIt<AppEnv>());

/// 인증 기능을 수정하지 않고 기존 세션 수명을 구독한다. 토큰은 저장·로그하지 않는다.
final sessionConcertRepositoryProvider = Provider<ConcertManagementRepository>((
  ref,
) {
  final token = sessionProvider.select(
    (state) =>
        state.isLoading || state.hasError ? null : state.value?.accessToken,
  );
  ref.watch(token);
  final repository = getIt<ConcertManagementRepository>();
  ref.listen(token, (previous, next) {
    if (previous != next) repository.endSession();
  });
  ref.onDispose(repository.endSession);
  return repository;
});

/// 로그인 세션마다 새 일정 저장소. 일정 API가 없어 앱이 기억하는 일정을 다른 계정에 보이지 않게 한다.
final sessionScheduleRepositoryProvider = Provider<ScheduleRepository>((ref) {
  ref.watch(
    sessionProvider.select(
      (state) =>
          state.isLoading || state.hasError ? null : state.value?.accessToken,
    ),
  );
  final repository = getIt<ScheduleRepository>();
  if (repository is SessionScheduleRepository) ref.onDispose(repository.close);
  return repository;
});
