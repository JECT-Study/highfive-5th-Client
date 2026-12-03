import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/push/push_service.dart';
import 'package:highfive/features/notifications/data/repositories/notification_preferences_repository.dart';
import 'package:highfive/features/notifications/models/notification_preferences.dart';
import 'package:highfive/features/notifications/presentation/providers/notification_providers.dart';
import 'package:highfive/features/notifications/presentation/view_models/notification_settings_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// 저장을 기록하고, [failSave]면 실패한다.
class _FakePreferencesRepository implements NotificationPreferencesRepository {
  _FakePreferencesRepository([this.stored = const NotificationPreferences()]);

  NotificationPreferences stored;
  bool failSave = false;
  int saveCount = 0;

  @override
  Future<NotificationPreferences> load() async => stored;

  @override
  Future<void> save(NotificationPreferences preferences) async {
    saveCount++;
    if (failSave) throw StateError('save failed');
    stored = preferences;
  }

  @override
  Future<bool> wasPermissionAsked() async => false;

  @override
  Future<void> markPermissionAsked() async {}
}

/// OS 권한을 [permitted]로 흉내 낸다. 창을 띄우면 [requests]를 센다.
class _FakePushService extends UnavailablePushService {
  _FakePushService({this.permitted = true});

  bool permitted;
  int requests = 0;

  @override
  Future<bool> requestPermission() async {
    requests++;
    return permitted;
  }

  @override
  Future<bool> isPermitted() async => permitted;
}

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

void main() {
  test('처음에는 모두 켜져 있고, 토글을 바꾸면 저장한다', () async {
    final repository = _FakePreferencesRepository();
    final container = _container(repository);
    final initial = await container.read(
      notificationSettingsViewModelProvider.future,
    );
    expect(initial.pushEnabled, isTrue);
    expect(NotificationTopic.values.every(initial.isOn), isTrue);

    await container
        .read(notificationSettingsViewModelProvider.notifier)
        .setTopic(NotificationTopic.chat, false);

    expect(repository.stored.isOn(NotificationTopic.chat), isFalse);
    expect(repository.stored.isOn(NotificationTopic.concert), isTrue);
  });

  test('푸시를 끈 동안 종류별 토글은 바뀌지 않는다', () async {
    final repository = _FakePreferencesRepository(
      const NotificationPreferences(pushEnabled: false),
    );
    final container = _container(repository);
    await container.read(notificationSettingsViewModelProvider.future);

    await container
        .read(notificationSettingsViewModelProvider.notifier)
        .setTopic(NotificationTopic.chat, false);

    expect(repository.saveCount, 0);
    expect(
      container
          .read(notificationSettingsViewModelProvider)
          .value!
          .isOn(NotificationTopic.chat),
      isTrue,
    );
  });

  test('저장이 실패하면 저장소 값으로 되돌린다', () async {
    final repository = _FakePreferencesRepository()..failSave = true;
    final container = _container(repository);
    await container.read(notificationSettingsViewModelProvider.future);

    await container
        .read(notificationSettingsViewModelProvider.notifier)
        .setPushEnabled(false);
    final reloaded = await container.read(
      notificationSettingsViewModelProvider.future,
    );

    expect(reloaded.pushEnabled, isTrue);
  });

  test('OS 알림이 꺼져 있으면 저장값과 무관하게 꺼진 것으로 보인다', () async {
    final container = _container(
      _FakePreferencesRepository(),
      push: _FakePushService(permitted: false),
    );

    final state = await container.read(
      notificationSettingsViewModelProvider.future,
    );

    expect(state.pushEnabled, isFalse);
  });

  test('푸시를 켤 때 OS가 거부하면 켜지 않고 false를 돌려준다', () async {
    final repository = _FakePreferencesRepository(
      const NotificationPreferences(pushEnabled: false),
    );
    final push = _FakePushService(permitted: false);
    final container = _container(repository, push: push);
    await container.read(notificationSettingsViewModelProvider.future);

    final changed = await container
        .read(notificationSettingsViewModelProvider.notifier)
        .setPushEnabled(true);

    expect(changed, isFalse);
    expect(push.requests, 1);
    expect(repository.saveCount, 0);
  });

  test('빠르게 여러 번 바꿔도 마지막 값이 마지막에 저장된다', () async {
    final repository = _FakePreferencesRepository();
    final container = _container(repository);
    await container.read(notificationSettingsViewModelProvider.future);
    final viewModel = container.read(
      notificationSettingsViewModelProvider.notifier,
    );

    await Future.wait([
      viewModel.setTopic(NotificationTopic.chat, false),
      viewModel.setTopic(NotificationTopic.chat, true),
      viewModel.setTopic(NotificationTopic.chat, false),
    ]);

    expect(repository.saveCount, 3);
    expect(repository.stored.isOn(NotificationTopic.chat), isFalse);
  });

  test('푸시를 켜고 끄면 푸시 설정이 바뀌었다고 알린다', () async {
    final container = _container(_FakePreferencesRepository());
    await container.read(notificationSettingsViewModelProvider.future);
    final viewModel = container.read(
      notificationSettingsViewModelProvider.notifier,
    );

    await viewModel.setPushEnabled(false);
    await viewModel.setPushEnabled(true);

    expect(container.read(pushPreferenceRevisionProvider), 2);
  });

  test('기기 저장 구현은 저장한 값을 다시 읽는다', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final repository = LocalNotificationPreferencesRepository(
      SharedPreferencesAsync(),
    );

    await repository.save(
      const NotificationPreferences().copyWith(
        topic: NotificationTopic.payment,
        topicEnabled: false,
      ),
    );
    final loaded = await repository.load();

    expect(loaded.pushEnabled, isTrue);
    expect(loaded.isOn(NotificationTopic.payment), isFalse);
    expect(loaded.isOn(NotificationTopic.chat), isTrue);
    expect(await repository.wasPermissionAsked(), isFalse);
    await repository.markPermissionAsked();
    expect(await repository.wasPermissionAsked(), isTrue);
  });
}
