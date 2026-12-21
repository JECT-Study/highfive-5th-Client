import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mixpanel_flutter/mixpanel_flutter.dart';
import 'package:mixpanel_flutter_session_replay/mixpanel_flutter_session_replay.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'analytics.dart';

/// Mixpanel 이벤트 분석과 세션 녹화. 녹화는 이벤트와 같은 사용자 ID로 묶는다.
///
/// 허용 여부는 Mixpanel SDK가 기기에 저장한다 (opt-in/opt-out). 처음에는 꺼져 있다.
/// 동의 팝업에 답했는지는 [_prefs]에 둔다 (값은 true/false뿐이다).
class MixpanelAnalytics implements Analytics {
  MixpanelAnalytics._(this._token, this._prefs, this._mixpanel);

  static const _answeredKey = 'analytics_consent_answered';

  static Future<MixpanelAnalytics> init(
    String token,
    SharedPreferencesAsync prefs,
  ) async {
    final analytics = MixpanelAnalytics._(
      token,
      prefs,
      await Mixpanel.init(
        token,
        trackAutomaticEvents: true,
        optOutTrackingDefault: true,
      ),
    );
    // 첫 화면을 늦추지 않게 녹화는 기다리지 않고 시작한다.
    analytics._enqueue(() async {
      if (await analytics._enabled()) await analytics._startReplay();
    });
    return analytics;
  }

  final String _token;
  final SharedPreferencesAsync _prefs;
  final Mixpanel _mixpanel;

  /// 녹화 SDK. 허용해서 시작하기 전에는 null이다. `SessionReplayHost`가 듣는다.
  final replay = ValueNotifier<MixpanelSessionReplay?>(null);

  /// 로그인한 사용자. 꺼진 동안 식별이 무시되므로 허용할 때 다시 식별한다.
  String? _userId;

  /// 식별·초기화·허용·이벤트를 부른 순서대로 보낸다. 로그아웃 직후 이벤트가 이전 계정에 붙지 않게 한다.
  Future<void> _queue = Future.value();

  @override
  bool get available => true;

  @override
  Future<bool> isEnabled() async {
    var enabled = false;
    await _enqueue(() async => enabled = await _enabled());
    return enabled;
  }

  @override
  Future<bool> shouldAskConsent() async {
    var answered = true;
    await _enqueue(
      () async => answered = await _prefs.getBool(_answeredKey) ?? false,
    );
    return !answered;
  }

  @override
  Future<void> setEnabled(bool enabled) => _enqueue(() async {
    await _prefs.setBool(_answeredKey, true);
    if (enabled) {
      _mixpanel.optInTracking();
      if (_userId case final userId?) await _mixpanel.identify(userId);
      await _startReplay();
    } else {
      _mixpanel.optOutTracking();
      replay.value?.stopRecording();
    }
  });

  @override
  void track(String event, [Map<String, Object> properties = const {}]) =>
      _enqueue(() => _mixpanel.track(event, properties: properties));

  @override
  void identify(String userId) {
    _userId = userId;
    _enqueue(() async {
      await _mixpanel.identify(userId);
      replay.value?.identify(userId);
    });
  }

  @override
  void reset() {
    _userId = null;
    _enqueue(() async {
      _mixpanel.optOutTracking();
      replay.value?.stopRecording();
      await _prefs.remove(_answeredKey);
      await _mixpanel.reset();
      replay.value?.identify(await _mixpanel.getDistinctId());
    });
  }

  Future<bool> _enabled() async =>
      await _mixpanel.hasOptedOutTracking() == false;

  /// 화면은 가리지 않고 녹화한다. 입력칸은 SDK가 항상 가리고,
  /// 화면에 보이는 계좌번호·전화번호는 `ReplayMask`로 감싼 곳만 가린다.
  Future<void> _startReplay() async {
    if (replay.value case final current?) {
      current.startRecording();
      return;
    }
    final result = await MixpanelSessionReplay.initialize(
      token: _token,
      distinctId: await _mixpanel.getDistinctId(),
      options: const SessionReplayOptions(autoMaskedViews: {}),
    );
    if (result.success) {
      replay.value = result.instance;
    } else if (kDebugMode) {
      debugPrint('[Analytics] 녹화 시작 실패: ${result.error}');
    }
  }

  Future<void> _enqueue(Future<void> Function() action) =>
      _queue = _queue.then((_) => action()).catchError((Object error) {
        if (kDebugMode) debugPrint('[Analytics] 실패: ${error.runtimeType}');
      });
}
