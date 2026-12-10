import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/storage/secure_store.dart';
import '../../models/next_step.dart';
import '../../models/session.dart';
import '../../models/social_provider.dart';

/// 세션을 secure storage에 저장·복원·삭제한다.
///
/// `nextStep`도 같이 저장한다. 서버는 로그인·약관 동의 응답에서만 알려 주므로,
/// 약관 동의 전에 앱을 다시 켜도 약관 동의 시트로 돌아가게 하려면 앱이 기억해야 한다.
class SessionRepository {
  SessionRepository(this._store);

  final SecureStore _store;

  int get sessionGeneration => _store.sessionGeneration;

  /// 이 설치에서 앱을 한 번이라도 켰는지 (prefs). 토큰이 아니라 표시만 둔다.
  static const installedKey = 'auth.installed';

  /// 재설치 후 첫 실행이면 남아 있던 세션을 지운다.
  /// iOS 키체인은 앱을 지워도 남아서, 지우지 않으면 이전 세션(약관 동의 시트 등)으로 시작한다.
  /// prefs는 앱과 같이 지워지므로 표시가 없으면 새 설치로 본다.
  Future<void> clearIfReinstalled(SharedPreferencesAsync prefs) async {
    if (await prefs.getBool(installedKey) ?? false) return;
    await clear();
    await prefs.setBool(installedKey, true);
  }

  /// 저장된 세션. access token이 없으면 로그인 안 된 상태(null).
  /// 저장된 `nextStep`이 없거나 모르는 값이면 홈으로 본다.
  Future<Session?> restore() => _store.withSessionStorage(() async {
    final accessToken = await _store.read(SecureStore.accessTokenKey);
    if (accessToken == null || accessToken.isEmpty) return null;
    final refreshToken = await _store.read(SecureStore.refreshTokenKey);
    final nextStep = await _store.read(SecureStore.nextStepKey);
    final provider = await _store.read(SecureStore.providerKey);
    return Session(
      accessToken: accessToken,
      refreshToken: refreshToken,
      nextStep: NextStep.values.asNameMap()[nextStep] ?? NextStep.home,
      provider: SocialProvider.values.asNameMap()[provider],
    );
  });

  Future<void> save(Session session) => _store.replaceSession(() async {
    // access token이 있어야 세션을 복원한다. 중간에 중단된 저장은 복원하지 않는다.
    await _store.delete(SecureStore.accessTokenKey);
    final refreshToken = session.refreshToken;
    if (refreshToken == null) {
      await _store.delete(SecureStore.refreshTokenKey);
    } else {
      await _store.write(SecureStore.refreshTokenKey, refreshToken);
    }
    await _store.write(SecureStore.nextStepKey, session.nextStep.name);
    final provider = session.provider;
    if (provider == null) {
      await _store.delete(SecureStore.providerKey);
    } else {
      await _store.write(SecureStore.providerKey, provider.name);
    }
    await _store.write(SecureStore.accessTokenKey, session.accessToken);
  });

  /// `nextStep`만 바꾼다. 토큰은 건드리지 않아, 그 사이 로그아웃했어도 토큰이 되살아나지 않는다.
  Future<void> saveNextStep(NextStep nextStep) => _store.withSessionStorage(
    () => _store.write(SecureStore.nextStepKey, nextStep.name),
  );

  Future<void> clear() => _store.replaceSession(() async {
    await _store.delete(SecureStore.accessTokenKey);
    await _store.delete(SecureStore.refreshTokenKey);
    await _store.delete(SecureStore.nextStepKey);
    await _store.delete(SecureStore.providerKey);
  });
}
