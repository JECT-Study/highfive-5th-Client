import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/push/push_service.dart';
import 'package:highfive/features/notifications/data/repositories/notification_preferences_repository.dart';
import 'package:highfive/features/notifications/models/notification_failure.dart';
import 'package:highfive/features/notifications/models/notification_preferences.dart';
import 'package:highfive/features/notifications/presentation/providers/notification_providers.dart';
import 'package:highfive/features/notifications/presentation/view_models/notification_settings_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../fake_notification_preferences_repository.dart';

/// OS 권한을 [permitted]로 흉내 낸다. 창을 띄우면 [requests]를 센다.
class _FakePushService extends UnavailablePushService {
  _FakePushService({this.permitted = true, bool? grant})
    : grant = grant ?? permitted;

  bool permitted;

  /// 권한 창에서 고를 답.
  final bool grant;
  int requests = 0;

  @override
  Future<bool> requestPermission() async {
    requests++;
    if (grant) permitted = true;
    return permitted;
  }

  @override
  Future<bool> isPermitted() async => permitted;
}

const _failure = NotificationFailure(NotificationFailureReason.network);

final _allOff = NotificationPreferences.all(enabled: false);

ProviderContainer _container(
  NotificationPreferencesRepository repository, {
  PushService? push,
}) {
  final container = ProviderContainer(
    overrides: [
      notificationPreferencesRepositoryProvider.overrideWithValue(repository),
      pushServiceProvider.overrideWithValue(push ?? _FakePushService()),
    ],
  );
  addTearDown(container.dispose);
  container.listen(notificationSettingsViewModelProvider, (_, _) {});
  return container;
}

NotificationSettingsState _state(ProviderContainer container) =>
    container.read(notificationSettingsViewModelProvider).value!;

NotificationSettingsViewModel _viewModel(ProviderContainer container) =>
    container.read(notificationSettingsViewModelProvider.notifier);

void main() {
  group('NotificationSettingsState', () {
    test('푸시 알림 받기는 OS 권한이 있고 하나라도 켜져 있을 때만 켜진다', () {
      const some = NotificationPreferences(
        topics: {
          NotificationTopic.chat: false,
          NotificationTopic.invitation: false,
          NotificationTopic.concert: true,
          NotificationTopic.payment: false,
        },
      );

      expect(
        const NotificationSettingsState(
          preferences: some,
          permitted: true,
        ).pushEnabled,
        isTrue,
      );
      expect(
        NotificationSettingsState(
          preferences: _allOff,
          permitted: true,
        ).pushEnabled,
        isFalse,
      );
      const denied = NotificationSettingsState(
        preferences: NotificationPreferences(),
        permitted: false,
      );
      expect(denied.pushEnabled, isFalse);
      expect(denied.isOn(NotificationTopic.chat), isFalse);
    });
  });

  test('서버 값을 읽고, 토글을 바꾸면 4개를 모두 저장한다', () async {
    final repository = FakeNotificationPreferencesRepository();
    final container = _container(repository);
    final initial = await container.read(
      notificationSettingsViewModelProvider.future,
    );
    expect(initial.pushEnabled, isTrue);
    expect(NotificationTopic.values.every(initial.isOn), isTrue);

    await _viewModel(container).setTopic(NotificationTopic.chat, false);

    final saved = repository.saved.single;
    expect(saved.isOn(NotificationTopic.chat), isFalse);
    expect(saved.isOn(NotificationTopic.concert), isTrue);
    expect(_state(container).isOn(NotificationTopic.chat), isFalse);
  });

  test('푸시를 끄면 서버 값 4개를 모두 끈다', () async {
    final repository = FakeNotificationPreferencesRepository();
    final container = _container(repository);
    await container.read(notificationSettingsViewModelProvider.future);

    expect(await _viewModel(container).setPushEnabled(false), isTrue);

    expect(repository.saved.single, _allOff);
    expect(_state(container).pushEnabled, isFalse);
  });

  test('모두 꺼진 상태에서 푸시를 켜면 4개를 모두 켠다', () async {
    final repository = FakeNotificationPreferencesRepository(stored: _allOff);
    final container = _container(repository);
    await container.read(notificationSettingsViewModelProvider.future);

    await _viewModel(container).setPushEnabled(true);

    expect(repository.saved.single, const NotificationPreferences());
    expect(_state(container).pushEnabled, isTrue);
  });

  test('푸시를 끈 동안 종류별 토글은 바뀌지 않는다', () async {
    final repository = FakeNotificationPreferencesRepository(stored: _allOff);
    final container = _container(repository);
    await container.read(notificationSettingsViewModelProvider.future);

    await _viewModel(container).setTopic(NotificationTopic.chat, true);

    expect(repository.saved, isEmpty);
  });

  test('OS 알림이 꺼져 있으면 서버 값과 무관하게 꺼진 것으로 보인다', () async {
    final container = _container(
      FakeNotificationPreferencesRepository(),
      push: _FakePushService(permitted: false),
    );

    final state = await container.read(
      notificationSettingsViewModelProvider.future,
    );

    expect(state.pushEnabled, isFalse);
  });

  test('OS가 거부하면 켜지 않고 false를 돌려준다', () async {
    final repository = FakeNotificationPreferencesRepository(stored: _allOff);
    final push = _FakePushService(permitted: false);
    final container = _container(repository, push: push);
    await container.read(notificationSettingsViewModelProvider.future);

    final changed = await _viewModel(container).setPushEnabled(true);

    expect(changed, isFalse);
    expect(push.requests, 1);
    expect(repository.saved, isEmpty);
    expect(container.read(pushPreferenceRevisionProvider), 0);
  });

  test('OS 권한만 꺼져 있었으면 서버 값은 두고 권한만 켠 뒤 토큰을 다시 등록하게 알린다', () async {
    final repository = FakeNotificationPreferencesRepository();
    final push = _FakePushService(permitted: false, grant: true);
    final container = _container(repository, push: push);
    expect(
      (await container.read(notificationSettingsViewModelProvider.future))
          .pushEnabled,
      isFalse,
    );

    expect(await _viewModel(container).setPushEnabled(true), isTrue);

    expect(repository.saved, isEmpty);
    expect(_state(container).pushEnabled, isTrue);
    expect(container.read(pushPreferenceRevisionProvider), 1);
  });

  test('저장이 실패하면 서버가 확인한 값으로 되돌리고 안내를 한 번 띄운다', () async {
    final repository = FakeNotificationPreferencesRepository()
      ..saveError = _failure;
    final container = _container(repository);
    await container.read(notificationSettingsViewModelProvider.future);

    await _viewModel(container).setTopic(NotificationTopic.chat, false);

    expect(_state(container).isOn(NotificationTopic.chat), isTrue);
    expect(_state(container).saveFailed, isTrue);
    _viewModel(container).saveFailureShown();
    expect(_state(container).saveFailed, isFalse);
  });

  test('탈퇴했거나 없는 회원(AUTH_004)이면 되돌리기만 하고 안내는 띄우지 않는다', () async {
    final repository = FakeNotificationPreferencesRepository()
      ..saveError = const NotificationFailure(
        NotificationFailureReason.userNotFound,
      );
    final container = _container(repository);
    await container.read(notificationSettingsViewModelProvider.future);

    await _viewModel(container).setPushEnabled(false);

    expect(_state(container).pushEnabled, isTrue);
    expect(_state(container).saveFailed, isFalse);
  });

  test('빠르게 여러 번 바꿔도 차례로 저장하고 마지막 값이 남는다', () async {
    final repository = FakeNotificationPreferencesRepository();
    final container = _container(repository);
    await container.read(notificationSettingsViewModelProvider.future);
    final gate = repository.saveGate = Completer();

    final saves = [
      _viewModel(container).setTopic(NotificationTopic.chat, false),
      _viewModel(container).setTopic(NotificationTopic.concert, false),
    ];
    // 응답 전에도 두 토글이 바로 바뀌어 보인다.
    expect(_state(container).isOn(NotificationTopic.chat), isFalse);
    expect(_state(container).isOn(NotificationTopic.concert), isFalse);
    gate.complete();
    await Future.wait(saves);

    expect(repository.saved, hasLength(2));
    expect(repository.stored.isOn(NotificationTopic.chat), isFalse);
    expect(repository.stored.isOn(NotificationTopic.concert), isFalse);
    expect(_state(container).isOn(NotificationTopic.chat), isFalse);
  });

  test('불러오지 못하면 오류이고 다시 시도로 다시 읽는다', () async {
    final repository = FakeNotificationPreferencesRepository()
      ..loadError = _failure;
    final container = _container(repository);

    await expectLater(
      container.read(notificationSettingsViewModelProvider.future),
      throwsA(isA<NotificationFailure>()),
    );
    repository.loadError = null;
    _viewModel(container).refresh();

    expect(
      (await container.read(notificationSettingsViewModelProvider.future))
          .pushEnabled,
      isTrue,
    );
  });

  test('dev 예시 모드의 기기 저장 구현은 저장한 값을 다시 읽는다', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final repository = LocalNotificationPreferencesRepository(
      SharedPreferencesAsync(),
    );

    await repository.save(
      const NotificationPreferences().copyWith(
        topic: NotificationTopic.payment,
        enabled: false,
      ),
    );
    final loaded = await repository.load();

    expect(loaded.isOn(NotificationTopic.payment), isFalse);
    expect(loaded.isOn(NotificationTopic.chat), isTrue);
    expect(await repository.wasPermissionAsked(), isFalse);
    await repository.markPermissionAsked();
    expect(await repository.wasPermissionAsked(), isTrue);
  });
}
