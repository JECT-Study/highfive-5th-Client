import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/notifications/models/notification_failure.dart';
import 'package:highfive/features/notifications/presentation/providers/notification_providers.dart';
import 'package:highfive/features/notifications/presentation/view_models/notification_list_view_model.dart';

import '../../fake_notification_repository.dart';

ProviderContainer _container(FakeNotificationRepository repository) {
  final container = ProviderContainer(
    overrides: [
      notificationRepositoryProvider.overrideWithValue(repository),
      notificationClockProvider.overrideWithValue(() => testNow),
    ],
  );
  addTearDown(container.dispose);
  // 홈이 보는 동안처럼 구독해 둔다.
  container.listen(notificationUnreadCountProvider, (_, _) {});
  return container;
}

void main() {
  test('서버 안 읽은 수를 읽고, 새 알림 신호가 오면 다시 읽는다', () async {
    final repository = FakeNotificationRepository([testNotification(1)]);
    final container = _container(repository);
    expect(await container.read(notificationUnreadCountProvider.future), 1);

    repository.items.add(testNotification(2));
    container.read(notificationRevisionProvider.notifier).bump();

    expect(await container.read(notificationUnreadCountProvider.future), 2);
    expect(repository.unreadCountCalls, 2);
  });

  test('읽지 못하면 점을 숨긴다(0)', () async {
    final repository = FakeNotificationRepository([testNotification(1)])
      ..unreadCountError = const NotificationFailure(
        NotificationFailureReason.network,
      );
    final container = _container(repository);

    expect(await container.read(notificationUnreadCountProvider.future), 0);
  });

  test('알림 화면에서 읽음·모두 읽음을 바꾸면 안 읽은 수를 다시 읽는다', () async {
    final repository = FakeNotificationRepository([
      testNotification(1),
      testNotification(2),
    ]);
    final container = _container(repository);
    container.listen(notificationListViewModelProvider, (_, _) {});
    await container.read(notificationListViewModelProvider.future);
    expect(await container.read(notificationUnreadCountProvider.future), 2);
    final viewModel = container.read(
      notificationListViewModelProvider.notifier,
    );

    await viewModel.markRead(1);
    expect(await container.read(notificationUnreadCountProvider.future), 1);

    await viewModel.markAllRead();
    expect(await container.read(notificationUnreadCountProvider.future), 0);
  });

  test('모두 읽음 응답 전에 알림 화면이 닫혀도 안 읽은 수를 다시 읽는다', () async {
    final repository = FakeNotificationRepository([testNotification(1)]);
    final container = _container(repository);
    final screen = container.listen(
      notificationListViewModelProvider,
      (_, _) {},
    );
    await container.read(notificationListViewModelProvider.future);
    expect(await container.read(notificationUnreadCountProvider.future), 1);
    final gate = repository.markAllGate = Completer();

    final marking = container
        .read(notificationListViewModelProvider.notifier)
        .markAllRead();
    screen.close();
    await Future<void>.delayed(Duration.zero);
    gate.complete();
    await marking;

    expect(await container.read(notificationUnreadCountProvider.future), 0);
  });
}
