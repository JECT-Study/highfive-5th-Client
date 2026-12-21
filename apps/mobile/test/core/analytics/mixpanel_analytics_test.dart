import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/analytics/mixpanel_analytics.dart';
import 'package:mixpanel_flutter/mixpanel_flutter.dart';
import 'package:mixpanel_flutter_session_replay/mixpanel_flutter_session_replay.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Storage {
  bool? answered;
  bool failReads = false;
  bool failWrites = false;
  Future<void>? pendingWrite;
  void Function()? beforeWrite;
}

class _Prefs extends Fake implements SharedPreferencesAsync {
  _Prefs(this.storage);
  final _Storage storage;

  @override
  Future<bool?> getBool(String key) async {
    if (storage.failReads) throw StateError('read failed');
    return storage.answered;
  }

  @override
  Future<void> setBool(String key, bool value) async {
    storage.beforeWrite?.call();
    await storage.pendingWrite;
    if (storage.failWrites) throw StateError('write failed');
    storage.answered = value;
  }

  @override
  Future<void> remove(String key) async {
    if (storage.failWrites) throw StateError('remove failed');
    storage.answered = null;
  }
}

class _Events extends Fake implements Mixpanel {
  bool disabled = true;
  String id = 'anonymous';
  int resets = 0;
  final events = <String>[];

  @override
  Future<bool> hasOptedOutTracking() async => disabled;
  @override
  void optInTracking() => disabled = false;
  @override
  void optOutTracking() => disabled = true;
  @override
  Future<String> getDistinctId() async => id;
  @override
  Future<void> identify(String distinctId) async => id = distinctId;
  @override
  Future<void> reset() async {
    resets++;
    id = 'anonymous';
  }

  @override
  Future<void> track(
    String eventName, {
    Map<String, Object?>? properties,
  }) async {
    events.add(eventName);
  }
}

class _Replay extends Fake implements MixpanelSessionReplay {
  int started = 0;
  int stopped = 0;
  bool triggersDisabled = false;
  @override
  void disableEventTriggers() => triggersDisabled = true;
  @override
  void startRecording({double sessionsPercent = 100}) => started++;
  @override
  void stopRecording() => stopped++;
}

void main() {
  late _Storage prefs;
  late _Events events;
  late _Replay replay;
  late MixpanelAnalytics analytics;
  final owners = <String>[];
  late SessionReplayOptions options;

  setUp(() {
    owners.clear();
    prefs = _Storage();
    events = _Events();
    replay = _Replay();
    analytics = MixpanelAnalytics(events, _Prefs(prefs), (owner, config) async {
      owners.add(owner);
      options = config;
      return replay;
    });
  });

  test('세션 확정 전에는 복원·전송하지 않고 같은 사용자에게만 기존 허용을 복원한다', () async {
    prefs.answered = true;
    events
      ..id = '7'
      ..disabled = false;
    analytics.track('before');
    expect(await analytics.isEnabled(), isFalse);
    expect(owners, isEmpty);
    analytics.identify('7');
    expect(await analytics.isEnabled(), isTrue);
    analytics.track('after');
    expect(await analytics.shouldAskConsent(), isFalse);
    expect(events.events, ['after']);
    expect(owners, ['7']);
    expect(options.autoRecordSessionsPercent, 0);
    expect(options.remoteSettingsMode, RemoteSettingsMode.disabled);
    expect(options.autoMaskedViews, containsAll(AutoMaskedView.values));
    expect(replay.triggersDisabled, isTrue);
    expect(replay.started, 1);
  });

  test('기기에 남은 다른 사용자 허용은 복원하지 않고 새로 묻는다', () async {
    prefs.answered = true;
    events
      ..id = '7'
      ..disabled = false;
    analytics.identify('8');
    expect(await analytics.shouldAskConsent(), isTrue);
    expect(await analytics.isEnabled(), isFalse);
    expect(events.disabled, isTrue);
    expect(owners, isEmpty);
  });

  test('동의를 읽지 못하면 SDK에 남아 있던 허용도 중단하고 다시 묻는다', () async {
    prefs.failReads = true;
    events
      ..disabled = false
      ..id = '7';
    analytics.identify('7');
    analytics.track('unconfirmed');
    expect(await analytics.shouldAskConsent(), isTrue);
    expect(events.disabled, isTrue);
    expect(events.events, isEmpty);
    expect(owners, isEmpty);
  });

  test('저장 완료를 기다리는 허용은 철회한 뒤 뒤늦게 수집을 켜지 않는다', () async {
    analytics.identify('7');
    final started = Completer<void>();
    final release = Completer<void>();
    prefs.beforeWrite = () {
      if (!started.isCompleted) started.complete();
    };
    prefs.pendingWrite = release.future;
    final grant = analytics.setEnabled(true);
    await started.future;
    final revoke = analytics.setEnabled(false);
    release.complete();
    await Future.wait([grant, revoke]);
    expect(await analytics.isEnabled(), isFalse);
    expect(events.disabled, isTrue);
    expect(owners, isEmpty);
  });

  test('허용을 저장하지 못하면 식별·이벤트·녹화를 시작하지 않는다', () async {
    prefs.failWrites = true;
    analytics.identify('7');
    await analytics.setEnabled(true);
    analytics.track('unsaved');
    expect(await analytics.isEnabled(), isFalse);
    expect(events.disabled, isTrue);
    expect(events.events, isEmpty);
    expect(owners, isEmpty);
  });

  test('백그라운드에서 준비된 녹화는 동의가 남아 있어야만 복귀 때 시작한다', () async {
    analytics.identify('7');
    analytics.onBackground();
    await analytics.setEnabled(true);
    expect(replay.started, 0);
    analytics.onForeground();
    expect(replay.started, 1);
    analytics.onBackground();
    await analytics.setEnabled(false);
    analytics.onForeground();
    expect(replay.started, 1);
    expect(replay.stopped, 1);
  });

  test('철회 저장에 실패해도 쓰기 전에 수집과 녹화를 차단하고 복귀 때 켜지 않는다', () async {
    analytics.identify('7');
    await analytics.setEnabled(true);
    expect(analytics.replay.value, same(replay));
    var stoppedBeforeWrite = false;
    prefs
      ..failWrites = true
      ..beforeWrite = () {
        stoppedBeforeWrite =
            events.disabled &&
            replay.stopped > 0 &&
            analytics.replay.value == null;
      };
    await analytics.setEnabled(false);
    analytics.onForeground();
    analytics.track('after_opt_out');
    expect(await analytics.isEnabled(), isFalse);
    expect(stoppedBeforeWrite, isTrue);
    expect(events.events, isEmpty);
    expect(replay.started, 1);
  });

  test('늦게 끝난 녹화 초기화는 철회 뒤 화면에 연결하거나 다시 시작하지 않는다', () async {
    final init = Completer<void>();
    final entered = Completer<void>();
    analytics = MixpanelAnalytics(events, _Prefs(prefs), (owner, config) async {
      entered.complete();
      await init.future;
      return replay;
    });
    analytics.identify('7');
    final enabled = analytics.setEnabled(true);
    await entered.future;
    final withdrawn = analytics.setEnabled(false);
    expect(events.disabled, isTrue);
    init.complete();
    await Future.wait([enabled, withdrawn]);
    expect(replay.started, 0);
    expect(analytics.replay.value, isNull);
    expect(await analytics.isEnabled(), isFalse);
  });

  test('로그아웃 중 저장소 삭제가 실패해도 새 계정으로 녹화하지 않는다', () async {
    analytics.identify('7');
    await analytics.setEnabled(true);
    prefs.failWrites = true;
    analytics.reset();
    analytics.identify('8');
    analytics.onForeground();
    expect(await analytics.isEnabled(), isFalse);
    expect(events.resets, 1);
    expect(events.disabled, isTrue);
    expect(analytics.replay.value, isNull);
    expect(replay.started, 1);
    expect(owners, ['7']);
    expect(await analytics.shouldAskConsent(), isTrue);
  });
}
