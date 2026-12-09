import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/notifications/data/repositories/dev_notification_samples.dart';
import 'package:highfive/features/notifications/data/repositories/notification_repository.dart';
import 'package:highfive/features/notifications/models/app_notification.dart';
import 'package:highfive/features/notifications/models/notification_failure.dart';
import 'package:highfive/features/notifications/presentation/providers/notification_providers.dart';
import 'package:highfive/features/notifications/presentation/view_models/notification_list_view_model.dart';

import '../../fake_notification_repository.dart';

final _now = testNow;

AppNotification _item(
  int id,
  DateTime receivedAt, {
  NotificationCategory category = NotificationCategory.inquiry,
  bool read = false,
}) => testNotification(
  id,
  receivedAt: receivedAt,
  category: category,
  read: read,
);

ProviderContainer _container(NotificationRepository repository) {
  final container = ProviderContainer(
    overrides: [
      notificationRepositoryProvider.overrideWithValue(repository),
      notificationClockProvider.overrideWithValue(() => _now),
    ],
  );
  addTearDown(container.dispose);
  // autoDispose라 테스트 동안 구독해 둔다.
  container.listen(notificationListViewModelProvider, (_, _) {});
  return container;
}

NotificationListState _state(ProviderContainer container) =>
    container.read(notificationListViewModelProvider).value!;

NotificationListViewModel _viewModel(ProviderContainer container) =>
    container.read(notificationListViewModelProvider.notifier);

List<int> _ids(List<AppNotification> items) => [
  for (final item in items) item.id,
];

/// [count]개를 최신순으로. ID는 1부터.
List<AppNotification> _many(int count) => [
  for (var i = 1; i <= count; i++)
    _item(i, _now.subtract(Duration(minutes: i))),
];

void main() {
  group('NotificationListState.groups', () {
    test('오늘·이번 주(월요일부터)·이전으로 나누고 빈 묶음은 뺀다', () {
      final state = NotificationListState(
        now: _now,
        notifications: [
          _item(1, DateTime(2026, 12, 2, 0, 5)),
          _item(2, DateTime(2026, 11, 30, 9)),
          _item(3, DateTime(2026, 11, 29, 23)),
        ],
      );

      final groups = state.groups;

      expect(
        [for (final g in groups) g.period],
        [
          NotificationPeriod.today,
          NotificationPeriod.thisWeek,
          NotificationPeriod.earlier,
        ],
      );
      expect(_ids(groups[0].items), [1]);
      expect(_ids(groups[1].items), [2]);
      expect(_ids(groups[2].items), [3]);
    });

    test('칩을 고르면 그 분류만 남고, 역할·모르는 분류는 전체에서만 보인다', () {
      final items = [
        _item(1, _now),
        _item(2, _now, category: NotificationCategory.ticket),
        _item(3, _now, category: NotificationCategory.role),
        _item(4, _now, category: NotificationCategory.other),
      ];
      final all = NotificationListState(now: _now, notifications: items);
      final ticket = NotificationListState(
        now: _now,
        notifications: items,
        filter: NotificationCategory.ticket,
      );

      expect(_ids(all.groups.single.items), [1, 2, 3, 4]);
      expect(_ids(ticket.groups.single.items), [2]);
    });

    test('다음 페이지가 있으면 비어 있지 않고 모두 읽음을 켠다', () {
      final state = NotificationListState(
        now: _now,
        notifications: [_item(1, _now, read: true)],
        hasNext: true,
      );

      expect(state.isEmpty, isFalse);
      expect(state.hasUnread, isTrue);
      expect(
        NotificationListState(
          now: _now,
          notifications: const [],
          hasNext: true,
        ).isEmpty,
        isFalse,
      );
    });
  });

  test('timeLabel은 지난 시간에 따라 방금·분·시간·일·날짜로 보인다', () {
    final state = NotificationListState(now: _now, notifications: const []);
    String label(DateTime at) => state.timeLabel(_item(0, at));

    expect(label(_now.subtract(const Duration(seconds: 30))), '방금');
    expect(label(_now.subtract(const Duration(minutes: 5))), '5분 전');
    expect(label(_now.subtract(const Duration(hours: 3))), '3시간 전');
    expect(label(DateTime(2026, 12, 1, 23)), '1일 전');
    expect(label(DateTime(2026, 11, 20, 9)), '11월 20일');
  });

  group('경계', () {
    test('1분·1시간·7일 경계와 조금 뒤 시각(기기 시계 차이)', () {
      final state = NotificationListState(now: _now, notifications: const []);
      String label(DateTime at) => state.timeLabel(_item(0, at));

      expect(label(_now.subtract(const Duration(seconds: 59))), '방금');
      expect(label(_now.subtract(const Duration(minutes: 1))), '1분 전');
      expect(label(_now.subtract(const Duration(minutes: 59))), '59분 전');
      expect(label(_now.subtract(const Duration(hours: 1))), '1시간 전');
      expect(label(DateTime(2026, 11, 26, 9)), '6일 전');
      expect(label(DateTime(2026, 11, 25, 23)), '11월 25일');
      expect(label(_now.add(const Duration(minutes: 3))), '방금');
    });

    test('일요일 밤과 월요일 0시는 다른 주, 조금 뒤 시각은 오늘이다', () {
      final state = NotificationListState(
        now: _now,
        notifications: [
          _item(1, _now.add(const Duration(minutes: 3))),
          _item(2, DateTime(2026, 11, 30)),
          _item(3, DateTime(2026, 11, 29, 23, 59)),
        ],
      );

      final periods = {
        for (final group in state.groups)
          for (final item in group.items) item.id: group.period,
      };
      expect(periods, {
        1: NotificationPeriod.today,
        2: NotificationPeriod.thisWeek,
        3: NotificationPeriod.earlier,
      });
    });

    test('월요일이면 오늘 말고는 이번 주가 없고, 해가 바뀌어도 나눈다', () {
      final monday = DateTime(2027, 1, 4, 9); // 월요일
      final state = NotificationListState(
        now: monday,
        notifications: [
          _item(1, DateTime(2027, 1, 4, 1)),
          _item(2, DateTime(2026, 12, 31, 23)),
        ],
      );

      expect(
        [for (final g in state.groups) g.period],
        [NotificationPeriod.today, NotificationPeriod.earlier],
      );
      expect(state.timeLabel(_item(0, DateTime(2026, 12, 31, 23))), '4일 전');
    });

    test('없는 알림이나 이미 읽은 알림은 서버에 보내지 않는다', () async {
      final repository = FakeNotificationRepository([
        _item(1, _now, read: true),
      ]);
      final container = _container(repository);
      await container.read(notificationListViewModelProvider.future);

      await _viewModel(container).markRead(99);
      await _viewModel(container).markRead(1);
      await _viewModel(container).markAllRead();

      expect(repository.markReadIds, isEmpty);
      expect(repository.markAllCount, 0);
    });
  });

  group('페이지', () {
    test('첫 페이지를 읽고 다음 페이지가 있는지 남긴다', () async {
      final repository = FakeNotificationRepository(_many(25));
      final container = _container(repository);

      final state = await container.read(
        notificationListViewModelProvider.future,
      );

      expect(state.notifications, hasLength(NotificationRepository.pageSize));
      expect(state.hasNext, isTrue);
      expect(repository.fetchedPages, [1]);
    });

    test('다음 페이지는 읽은 개수로 정하고 겹친 알림은 뺀다', () async {
      final repository = FakeNotificationRepository(_many(25));
      final container = _container(repository);
      await container.read(notificationListViewModelProvider.future);
      // 그 사이 새 알림이 와서 서버 목록이 한 칸 밀렸다.
      repository.items.insert(0, _item(100, _now));

      await _viewModel(container).loadMore();

      final state = _state(container);
      expect(repository.fetchedPages, [1, 2]);
      expect(state.notifications, hasLength(25));
      expect(_ids(state.notifications).toSet(), hasLength(25));
      expect(state.hasNext, isFalse);
    });

    test('다음 페이지가 실패하면 다시 부르지 않고 더 불러오기를 기다린다', () async {
      final repository = FakeNotificationRepository(_many(25));
      final container = _container(repository);
      await container.read(notificationListViewModelProvider.future);
      repository.fetchErrors.add(
        const NotificationFailure(NotificationFailureReason.network),
      );

      await _viewModel(container).loadMore();
      expect(_state(container).loadMoreFailed, isTrue);
      await _viewModel(container).loadMore();
      expect(repository.fetchedPages, [1, 2]);

      await _viewModel(container).retryLoadMore();
      expect(_state(container).loadMoreFailed, isFalse);
      expect(_state(container).notifications, hasLength(25));
    });

    test('다음 페이지를 읽는 동안 처음부터 다시 읽으면 늦은 다음 페이지는 버린다', () async {
      final repository = FakeNotificationRepository(_many(25));
      final container = _container(repository);
      await container.read(notificationListViewModelProvider.future);
      final gate = repository.pageGates[2] = Completer();

      final loading = _viewModel(container).loadMore();
      await _viewModel(container).reload();
      gate.complete();
      await loading;

      final state = _state(container);
      expect(state.notifications, hasLength(NotificationRepository.pageSize));
      expect(state.loadingMore, isFalse);
    });
  });

  test('새 알림 신호가 오면 고른 칩은 두고 첫 페이지를 다시 읽는다', () async {
    final repository = FakeNotificationRepository([_item(1, _now)]);
    final container = _container(repository);
    await container.read(notificationListViewModelProvider.future);
    _viewModel(container).selectFilter(NotificationCategory.ticket);
    repository.items.insert(
      0,
      _item(2, _now, category: NotificationCategory.ticket),
    );

    container.read(notificationRevisionProvider.notifier).bump();
    await Future<void>.delayed(Duration.zero);

    final state = _state(container);
    expect(_ids(state.notifications), [2, 1]);
    expect(state.filter, NotificationCategory.ticket);
  });

  test('다시 읽기가 실패하면 보던 목록을 그대로 둔다', () async {
    final repository = FakeNotificationRepository([_item(1, _now)]);
    final container = _container(repository);
    await container.read(notificationListViewModelProvider.future);
    repository.fetchErrors.add(
      const NotificationFailure(NotificationFailureReason.network),
    );

    await _viewModel(container).reload();

    expect(_ids(_state(container).notifications), [1]);
  });

  group('읽음', () {
    test('한 줄을 누르면 그 알림만 읽음이 되고 서버에 보낸다', () async {
      final repository = FakeNotificationRepository([
        _item(1, _now),
        _item(2, _now),
      ]);
      final container = _container(repository);
      await container.read(notificationListViewModelProvider.future);

      await _viewModel(container).markRead(1);

      expect(
        [for (final item in _state(container).notifications) item.read],
        [true, false],
      );
      expect(repository.markReadIds, [1]);
    });

    test('같은 줄을 빠르게 두 번 눌러도 한 번만 보낸다', () async {
      final repository = FakeNotificationRepository([_item(1, _now)]);
      final container = _container(repository);
      await container.read(notificationListViewModelProvider.future);

      await Future.wait([
        _viewModel(container).markRead(1),
        _viewModel(container).markRead(1),
      ]);

      expect(repository.markReadIds, [1]);
    });

    test('서버에 없는 알림(NOTIFICATION_001)이면 목록에서 뺀다', () async {
      final repository = FakeNotificationRepository([
        _item(1, _now),
        _item(2, _now),
      ]);
      final container = _container(repository);
      await container.read(notificationListViewModelProvider.future);
      repository.items.removeAt(0);

      await _viewModel(container).markRead(1);

      expect(_ids(_state(container).notifications), [2]);
    });

    test('그 밖의 실패면 안 읽음으로 되돌린다', () async {
      final repository = FakeNotificationRepository([_item(1, _now)])
        ..markReadError = const NotificationFailure(
          NotificationFailureReason.network,
        );
      final container = _container(repository);
      await container.read(notificationListViewModelProvider.future);

      await _viewModel(container).markRead(1);

      expect(_state(container).notifications.single.read, isFalse);
    });

    test('모두 읽음을 겹쳐 눌러도 서버에는 한 번만 보낸다', () async {
      final repository = FakeNotificationRepository([
        _item(1, _now),
        _item(2, _now),
      ]);
      final container = _container(repository);
      await container.read(notificationListViewModelProvider.future);

      await Future.wait([
        _viewModel(container).markAllRead(),
        _viewModel(container).markAllRead(),
      ]);

      expect(repository.markAllCount, 1);
      expect(_state(container).hasUnread, isFalse);
    });

    test('모두 읽음이 실패하면 목록은 두고 안내를 한 번 띄운다', () async {
      final repository = FakeNotificationRepository([_item(1, _now)])
        ..markAllError = const NotificationFailure(
          NotificationFailureReason.network,
        );
      final container = _container(repository);
      await container.read(notificationListViewModelProvider.future);

      await _viewModel(container).markAllRead();

      expect(_state(container).hasUnread, isTrue);
      expect(_state(container).notice, NotificationListNotice.markAllFailed);
      _viewModel(container).noticeShown();
      expect(_state(container).notice, isNull);
    });
  });

  test('첫 페이지가 실패하면 오류이고 다시 시도로 다시 읽는다', () async {
    final repository = FakeNotificationRepository([_item(1, _now)])
      ..fetchErrors.add(
        const NotificationFailure(NotificationFailureReason.network),
      );
    final container = _container(repository);

    await expectLater(
      container.read(notificationListViewModelProvider.future),
      throwsA(isA<NotificationFailure>()),
    );
    _viewModel(container).refresh();

    final state = await container.read(
      notificationListViewModelProvider.future,
    );
    expect(_ids(state.notifications), [1]);
  });

  test('dev 예시는 칩 분류와 역할을 모두 담는다', () {
    final samples = devNotificationSamples(_now);

    expect({
      for (final item in samples) item.category,
    }, NotificationCategory.values.toSet()..remove(NotificationCategory.other));
  });
}
