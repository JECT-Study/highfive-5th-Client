import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/session_expiry.dart';
import '../../models/account_restriction.dart';
import '../../models/next_step.dart';
import '../../models/session.dart';
import '../../models/session_notice.dart';
import '../providers/auth_providers.dart';
import '../providers/session_providers.dart';
import 'session_notice_view_model.dart';

/// 로그인 세션 (앱 공통, keepAlive). 값이 null이면 로그인 안 된 상태.
///
/// 앱 시작 시 저장된 세션을 복원하고, 로그인·로그아웃 때 저장소와 같이 바꾼다.
/// 서버가 세션을 끝내면(토큰 재발급 실패, 다른 기기 로그인 등) 로그아웃한다.
/// 다른 기기 로그인(`AUTH_008`)·이용 제한(`AUTH_010`)이면 로그인 화면이 보여 줄 안내를 먼저 남긴다.
/// 라우터가 이 값으로 로그인·홈 화면을 고른다(`app/router.dart`).
final sessionProvider = AsyncNotifierProvider<SessionViewModel, Session?>(
  SessionViewModel.new,
);

class SessionViewModel extends AsyncNotifier<Session?> {
  /// 같은 세션의 로그아웃만 중복으로 처리하지 않는다.
  int? _loggingOutGeneration;

  @override
  Future<Session?> build() async {
    // 서버 알림에는 반환값을 받을 호출자가 없다. 삭제 실패는 아래 AsyncError로 전달한다.
    final subscription = ref.read(sessionExpiryProvider).ends.listen((end) {
      if (_noticeOf(end) case final notice?) {
        ref.read(sessionNoticeProvider.notifier).show(notice);
      }
      signOut().ignore();
    });
    ref.onDispose(subscription.cancel);
    final repository = ref.read(sessionRepositoryProvider);
    final generation = repository.sessionGeneration;
    try {
      final stored = await repository.restore();
      if (!ref.mounted || generation == repository.sessionGeneration) {
        return stored;
      }
    } catch (_) {
      if (!ref.mounted || generation == repository.sessionGeneration) rethrow;
    }
    // 복원 중 로그인·로그아웃이 시작됐다. 그 명령이 게시하는 상태를 따른다.
    return future;
  }

  /// 로그인 성공 후 받은 세션을 저장한다.
  Future<void> signIn(Session session) => _replaceSession(session);

  /// 온보딩 한 단계를 마쳤다 (예: 약관 동의 저장). 서버가 준 다음 단계로 바꾸고 저장한다.
  /// 그 사이 로그아웃했으면 늦게 온 결과는 버린다.
  Future<void> updateNextStep(NextStep nextStep) async {
    final session = state.value;
    if (session == null || state.isLoading || state.hasError) return;
    final repository = ref.read(sessionRepositoryProvider);
    final generation = repository.sessionGeneration;
    await repository.saveNextStep(nextStep);
    if (!ref.mounted || generation != repository.sessionGeneration) return;
    state = AsyncData(session.copyWith(nextStep: nextStep));
  }

  /// 사용자가 로그아웃을 눌렀다. 서버의 리프레시 토큰을 지우고, 서버 호출이 실패해도
  /// 저장된 세션은 지운다 (명세: 앱은 응답과 상관없이 저장된 토큰을 지운다).
  Future<void> logout() async {
    final repository = ref.read(sessionRepositoryProvider);
    final generation = repository.sessionGeneration;
    if (state.value == null ||
        state.isLoading ||
        _loggingOutGeneration == generation) {
      return;
    }
    _loggingOutGeneration = generation;
    try {
      await ref.read(authRepositoryProvider).logout();
    } on Exception catch (error) {
      if (kDebugMode) debugPrint('[Session] 서버 로그아웃 실패, 저장된 토큰만 지운다: $error');
    } finally {
      if (_loggingOutGeneration == generation) _loggingOutGeneration = null;
    }
    if (ref.mounted && generation == repository.sessionGeneration) {
      await signOut();
    }
  }

  /// 저장된 세션을 지우고 로그인 안 된 상태로 바꾼다. 서버에는 알리지 않는다.
  /// 서버가 세션을 끝냈을 때(`SessionExpiry`)도 이것을 부른다.
  Future<void> signOut() => _replaceSession(null);

  static SessionNotice? _noticeOf(SessionEnd end) => switch (end.code) {
    'AUTH_008' => const OtherDeviceLoginNotice(),
    'AUTH_010' => AccountRestrictedNotice(
      AccountRestriction.fromData(end.data),
    ),
    _ => null,
  };

  Future<void> _replaceSession(Session? next) async {
    final repository = ref.read(sessionRepositoryProvider);
    final operation = next == null ? repository.clear() : repository.save(next);
    final generation = repository.sessionGeneration;
    // 기능별 요청·소켓은 세션이 대기로 바뀌는 시점에 닫힌다.
    if (state.value != null) state = const AsyncLoading();
    try {
      await operation;
      if (ref.mounted && generation == repository.sessionGeneration) {
        state = AsyncData(next);
      }
    } catch (error, stack) {
      if (ref.mounted &&
          generation == repository.sessionGeneration &&
          (next == null || state.isLoading)) {
        state = AsyncError(error, stack);
      }
      rethrow;
    }
  }
}
