import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mixpanel_flutter/mixpanel_flutter.dart';
import 'package:mixpanel_flutter_session_replay/mixpanel_flutter_session_replay.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../storage/secure_store.dart';
import 'analytics.dart';

typedef _CreateReplay = Future<MixpanelSessionReplay?> Function(
  String owner,
  SessionReplayOptions options,
);

/// 앱의 계정과 SDK의 저장된 신원이 일치할 때만 수집을 복원한다.
/// 거부한 계정은 SDK로 식별하지 않는다. 마지막 거부의 주인은 보안 저장소에만 둔다.
class MixpanelAnalytics implements Analytics {
  MixpanelAnalytics(
    this._events,
    this._prefs,
    this._store,
    this._createReplay, {
    this._settleDelay = const Duration(milliseconds: 50),
  });

  static const _answeredKey = 'analytics_consent_answered';

  /// SDK 반영을 기다리는 횟수. 기본 간격으로 최대 2초다.
  static const _settleAttempts = 40;
  static const _options = SessionReplayOptions(
    autoRecordSessionsPercent: 0,
    autoMaskedViews: {AutoMaskedView.text, AutoMaskedView.image},
  );

  static Future<MixpanelAnalytics> init(
    String token,
    SharedPreferencesAsync prefs,
    SecureStore store,
  ) async {
    final events = await Mixpanel.init(
      token,
      trackAutomaticEvents: false,
      optOutTrackingDefault: true,
    );
    return MixpanelAnalytics(events, prefs, store, (owner, options) async {
      final result = await MixpanelSessionReplay.initialize(
        token: token,
        distinctId: owner,
        options: options,
      );
      return result.success ? result.instance : null;
    });
  }

  final Mixpanel _events;
  final SharedPreferencesAsync _prefs;
  final SecureStore _store;
  final _CreateReplay _createReplay;
  final Duration _settleDelay;
  final replay = ValueNotifier<MixpanelSessionReplay?>(null);
  Future<void> _queue = Future.value();
  String? _userId;
  int _generation = 0;
  bool _enabled = false;
  bool _answered = false;
  bool _restoreOnLaunch = true;
  bool _foreground = true;

  @override
  bool get available => true;

  @override
  Future<bool> isEnabled() async {
    await _queue;
    return _enabled;
  }

  @override
  Future<bool> shouldAskConsent() async {
    await _queue;
    return _userId != null && !_answered;
  }

  @override
  void identify(String userId) {
    if (_userId == userId) return;
    if (_userId != null) reset();
    _userId = userId;
    final generation = ++_generation;
    // 로그아웃 시 저장소 삭제가 실패해도 다음 로그인에서 이전 답을 재사용하지 않는다.
    if (!_restoreOnLaunch) return;
    _restoreOnLaunch = false;
    unawaited(_enqueue(() => _restore(userId, generation)));
  }

  Future<void> _restore(String userId, int generation) async {
    final bool answered;
    final String? declinedBy;
    final bool optedIn;
    final bool ownerMatches;
    try {
      answered = await _prefs.getBool(_answeredKey) ?? false;
      declinedBy = await _store.read(SecureStore.analyticsDeclinedByKey);
      optedIn = await _events.hasOptedOutTracking() == false;
      ownerMatches = optedIn && await _events.getDistinctId() == userId;
    } catch (_) {
      if (generation == _generation) _stop();
      rethrow;
    }
    if (generation != _generation) return;
    // SDK에 이전 허용이 남더라도 명시적으로 거부한 기록을 우선한다.
    if (declinedBy == userId) {
      _stop();
      _answered = true;
    } else if (declinedBy == null && answered && ownerMatches) {
      _answered = true;
      _enabled = true;
      await _startReplay(userId, generation);
    } else if (optedIn || declinedBy != null || answered) {
      _stop();
      await _clearIdentity();
    }
  }

  @override
  Future<void> setEnabled(bool enabled) {
    final userId = _userId;
    if (userId == null) return Future.value();
    final generation = ++_generation;
    if (!enabled) {
      // 저장 실패나 이전 SDK 요청을 기다리는 동안에도 수집을 허용하지 않는다.
      _stop();
      _answered = true;
      return _enqueue(() async {
        await Future.wait([
          _store.write(SecureStore.analyticsDeclinedByKey, userId),
          _prefs.setBool(_answeredKey, false),
        ]);
      });
    }
    return _enqueue(() async {
      if (generation != _generation || _enabled) return;
      await _prefs.setBool(_answeredKey, true);
      if (generation != _generation) return;
      try {
        await _store.delete(SecureStore.analyticsDeclinedByKey);
        if (generation != _generation) return;
        _events.optInTracking();
        // 허용이 반영되기 전에 부른 identify는 SDK가 버린다.
        var applied = await _settled(
          generation,
          () async => await _events.hasOptedOutTracking() == false,
        );
        if (applied) {
          await _events.identify(userId);
          applied = await _settled(
            generation,
            () async => await _events.getDistinctId() == userId,
          );
        }
        if (generation != _generation) return;
        if (!applied) {
          _stop();
          return;
        }
      } catch (_) {
        _stop();
        rethrow;
      }
      if (generation != _generation) return;
      _answered = true;
      _enabled = true;
      await _startReplay(userId, generation);
    });
  }

  /// 허용·식별이 SDK에 반영됐는지. iOS SDK는 둘을 자체 대기열에서 처리하고 끝난 때를 알려 주지 않아
  /// 바로 읽으면 이전 상태가 보인다. 그사이 답이 바뀌었거나 끝내 반영되지 않으면 false다.
  Future<bool> _settled(int generation, Future<bool> Function() applied) async {
    for (var i = 0; i < _settleAttempts && generation == _generation; i++) {
      if (await applied()) return generation == _generation;
      await Future<void>.delayed(_settleDelay);
    }
    return false;
  }

  @override
  void track(String event, [Map<String, Object> properties = const {}]) {
    final generation = _generation;
    unawaited(
      _enqueue(() async {
        if (_enabled && generation == _generation) {
          await _events.track(event, properties: properties);
        }
      }),
    );
  }

  @override
  void reset() {
    _generation++;
    _restoreOnLaunch = false;
    _userId = null;
    _answered = false;
    _stop();
    unawaited(_enqueue(_clearIdentity));
  }

  void _stop() {
    _enabled = false;
    final previous = replay.value;
    replay.value = null;
    try {
      previous?.stopRecording();
    } finally {
      _events.optOutTracking();
    }
  }

  Future<void> _clearIdentity() async {
    try {
      await _events.reset();
    } finally {
      _events.optOutTracking();
      await Future.wait([
        _prefs.remove(_answeredKey),
        _store.delete(SecureStore.analyticsDeclinedByKey),
      ]);
    }
  }

  Future<void> _startReplay(String userId, int generation) async {
    final instance = await _createReplay(userId, _options);
    if (instance == null) return;
    instance.disableEventTriggers();
    if (!_enabled || generation != _generation) {
      instance.stopRecording();
      return;
    }
    replay.value = instance;
    if (_foreground) instance.startRecording();
  }

  /// 자동 녹화는 끈 상태로 유지한다. 앱이 다시 활성화될 때 현재 동의만 따른다.
  void onForeground() {
    _foreground = true;
    if (_enabled) replay.value?.startRecording();
  }

  // 녹화 중지는 SDK의 기본 백그라운드 정책이 담당한다. 늦게 초기화된
  // 인스턴스는 아직 SDK 위젯이 없어 전환 신호를 받지 못하므로 따로 막는다.
  void onBackground() => _foreground = false;

  Future<void> _enqueue(Future<void> Function() action) =>
      _queue = _queue.then((_) => action()).catchError((Object error) {
        if (kDebugMode) debugPrint('[Analytics] 실패: ${error.runtimeType}');
      });
}
