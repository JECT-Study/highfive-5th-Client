import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/analytics/mixpanel_analytics.dart';
import 'package:highfive/core/storage/secure_store.dart';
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

class _FailingWriteStore extends SecureStore {
  _FailingWriteStore() : super(const FlutterSecureStorage());

  @override
  Future<void> write(String key, String value) async =>
      throw StateError('secure write failed');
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

/// iOS SDK(mixpanel-swift 7.1.0)처럼 허용·거부·식별을 대기열에서 순서대로 늦게 반영한다.
/// 상태는 바로 읽히고, 아직 거부 상태일 때 부른 identify는 버린다.
class _QueuedEvents extends _Events {
  /// 허용을 끝내 반영하지 않는 SDK.
  bool refuses = false;

  @override
  void optInTracking() => Timer.run(() {
    if (!refuses) disabled = false;
  });
  @override
  void optOutTracking() => Timer.run(() {
    disabled = true;
    id = 'device';
  });
  @override
  Future<void> identify(String distinctId) async {
    if (disabled) return;
    Timer.run(() => id = distinctId);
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

  MixpanelAnalytics launch([SecureStore? store]) => MixpanelAnalytics(
    events,
    _Prefs(prefs),
    store ?? SecureStore(const FlutterSecureStorage()),
    (owner, config) async {
      owners.add(owner);
      options = config;
      return replay;
    },
    settleDelay: Duration.zero,
  );

  setUp(() {
    owners.clear();
    prefs = _Storage();
    FlutterSecureStorage.setMockInitialValues({});
    events = _Events();
    replay = _Replay();
    analytics = launch();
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

  for (final (user, shouldAsk) in [('7', false), ('8', true)]) {
    test(
      '거부 후 재시작하면 ${shouldAsk ? '다른 계정에는 새로 묻는다' : '같은 계정의 답을 유지한다'}',
      () async {
        analytics.identify('7');
        await analytics.setEnabled(false);

        // 거부 기록이 남은 상태에서 앱 객체만 새로 만든다.
        final restarted = launch()..identify(user);
        expect(await restarted.shouldAskConsent(), shouldAsk);
        expect(await restarted.isEnabled(), isFalse);
        expect(owners, isEmpty);
      },
    );
  }

  test('이전 버전의 계정 없는 응답만 남으면 수집하지 않고 새로 묻는다', () async {
    prefs.answered = true;
    analytics.identify('8');
    expect(await analytics.shouldAskConsent(), isTrue);
    expect(await analytics.isEnabled(), isFalse);
    expect(owners, isEmpty);
  });

  test('일반 설정 저장이 실패해도 같은 계정의 과거 SDK 허용을 복원하지 않는다', () async {
    analytics.identify('7');
    await analytics.setEnabled(true);
    prefs.failWrites = true;
    await analytics.setEnabled(false);
    events.disabled = false;

    final restarted = launch()..identify('7');
    expect(await restarted.isEnabled(), isFalse);
    expect(events.disabled, isTrue);
    expect(owners, ['7']);
  });

  test('거부한 계정 저장만 실패하면 과거 허용을 쓰지 않고 다시 묻는다', () async {
    final first = launch(_FailingWriteStore())..identify('7');
    await first.setEnabled(true);
    await first.setEnabled(false);
    // 앱 종료 직전 SDK의 영속 상태가 아직 허용이더라도 수집하면 안 된다.
    events.disabled = false;

    final restarted = launch()..identify('7');
    expect(await restarted.shouldAskConsent(), isTrue);
    expect(await restarted.isEnabled(), isFalse);
    expect(events.disabled, isTrue);
    expect(owners, ['7']);
  });

  test('거부 후 설정에서 직접 허용하면 다음 실행에서 해당 계정의 허용을 복원한다', () async {
    analytics.identify('7');
    await analytics.setEnabled(false);
    await analytics.setEnabled(true);

    final restarted = launch()..identify('7');
    expect(await restarted.isEnabled(), isTrue);
    expect(await restarted.shouldAskConsent(), isFalse);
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

  group('SDK가 허용과 식별을 늦게 반영해도', () {
    late _QueuedEvents queued;

    setUp(() {
      events = queued = _QueuedEvents();
      analytics = launch()..identify('7');
    });

    test('켜기·끄기·다시 켜기가 그대로 남는다', () async {
      for (final enabled in [true, false, true]) {
        await analytics.setEnabled(enabled);
        expect(await analytics.isEnabled(), enabled);
      }
      // 대기열이 비워진 뒤에도 현재 계정으로 허용된 상태다.
      await pumpEventQueue();
      expect((queued.disabled, queued.id), (false, '7'));
      analytics.track('after');
      expect(await analytics.isEnabled(), isTrue);
      expect(events.events, ['after']);
    });

    test('기다리는 동안 끄면 켜지 않는다', () async {
      final grant = analytics.setEnabled(true);
      await Future<void>.delayed(Duration.zero);
      final revoke = analytics.setEnabled(false);
      await Future.wait([grant, revoke]);
      await pumpEventQueue();
      expect(await analytics.isEnabled(), isFalse);
      expect(queued.disabled, isTrue);
      expect(analytics.replay.value, isNull);
    });

    test('끝내 반영되지 않으면 켜진 것으로 보지 않는다', () async {
      queued.refuses = true;
      await analytics.setEnabled(true);
      expect(await analytics.isEnabled(), isFalse);
      expect(owners, isEmpty);
    });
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
    analytics = MixpanelAnalytics(
      events,
      _Prefs(prefs),
      SecureStore(const FlutterSecureStorage()),
      (owner, config) async {
        entered.complete();
        await init.future;
        return replay;
      },
    );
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
