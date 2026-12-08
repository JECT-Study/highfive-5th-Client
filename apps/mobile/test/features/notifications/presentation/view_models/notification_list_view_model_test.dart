import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/notifications/data/repositories/dev_notification_samples.dart';
import 'package:highfive/features/notifications/data/repositories/notification_repository.dart';
import 'package:highfive/features/notifications/models/app_notification.dart';
import 'package:highfive/features/notifications/presentation/providers/notification_providers.dart';
import 'package:highfive/features/notifications/presentation/view_models/notification_list_view_model.dart';

/// 2026-12-02 수요일 정오. 이번 주는 11-30 월요일부터다.
final _now = DateTime(2026, 12, 2, 12);

AppNotification _item(
  String id,
  DateTime receivedAt, {
  NotificationKind kind = NotificationKind.inquiry,
  bool read = false,
}) => AppNotification(
  id: id,
  kind: kind,
  message: '알림 $id',
  receivedAt: receivedAt,
  read: read,
);

/// 메모리 저장소를 감싸 "모두 읽음" 호출 횟수를 센다.
class _CountingRepository extends SessionNotificationRepository {
  _CountingRepository(super.initial);

  int markAllCount = 0;
  int markReadCount = 0;

  @override
  Future<void> markRead(String id) async {
    markReadCount++;
    await super.markRead(id);
  }

  @override
  Future<void> markAllRead() async {
    markAllCount++;
    await Future<void>.delayed(Duration.zero);
    await super.markAllRead();
  }
}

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

List<String> _ids(List<AppNotification> items) => [
  for (final item in items) item.id,
];

void main() {
  group('NotificationListState.groups', () {
    test('오늘·이번 주(월요일부터)·이전으로 나누고 빈 묶음은 뺀다', () {
      final state = NotificationListState(
        now: _now,
        notifications: [
          _item('today', DateTime(2026, 12, 2, 0, 5)),
          _item('monday', DateTime(2026, 11, 30, 9)),
          _item('sunday', DateTime(2026, 11, 29, 23)),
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
      expect(_ids(groups[0].items), ['today']);
      expect(_ids(groups[1].items), ['monday']);
      expect(_ids(groups[2].items), ['sunday']);
    });

    test('칩을 고르면 그 종류만 남고, 역할 알림은 전체에서만 보인다', () {
      final items = [
        _item('inquiry', _now),
        _item('ticket', _now, kind: NotificationKind.ticketCanceled),
        _item('role', _now, kind: NotificationKind.leaderDelegated),
      ];
      final all = NotificationListState(now: _now, notifications: items);
      final ticket = NotificationListState(
        now: _now,
        notifications: items,
        filter: NotificationCategory.ticket,
      );

      expect(_ids(all.groups.single.items), ['inquiry', 'ticket', 'role']);
      expect(_ids(ticket.groups.single.items), ['ticket']);
    });
  });

  test('timeLabel은 지난 시간에 따라 방금·분·시간·일·날짜로 보인다', () {
    final state = NotificationListState(now: _now, notifications: const []);
    String label(DateTime at) => state.timeLabel(_item('x', at));

    expect(label(_now.subtract(const Duration(seconds: 30))), '방금');
    expect(label(_now.subtract(const Duration(minutes: 5))), '5분 전');
    expect(label(_now.subtract(const Duration(hours: 3))), '3시간 전');
    expect(label(DateTime(2026, 12, 1, 23)), '1일 전');
    expect(label(DateTime(2026, 11, 20, 9)), '11월 20일');
  });

  group('경계', () {
    test('1분·1시간·7일 경계와 조금 뒤 시각(기기 시계 차이)', () {
      final state = NotificationListState(now: _now, notifications: const []);
      String label(DateTime at) => state.timeLabel(_item('x', at));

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
          _item('future', _now.add(const Duration(minutes: 3))),
          _item('monday', DateTime(2026, 11, 30)),
          _item('sunday', DateTime(2026, 11, 29, 23, 59)),
        ],
      );

      final periods = {
        for (final group in state.groups)
          for (final item in group.items) item.id: group.period,
      };
      expect(periods, {
        'future': NotificationPeriod.today,
        'monday': NotificationPeriod.thisWeek,
        'sunday': NotificationPeriod.earlier,
      });
    });

    test('월요일이면 오늘 말고는 이번 주가 없고, 해가 바뀌어도 나눈다', () {
      final monday = DateTime(2027, 1, 4, 9); // 월요일
      final state = NotificationListState(
        now: monday,
        notifications: [
          _item('today', DateTime(2027, 1, 4, 1)),
          _item('lastYear', DateTime(2026, 12, 31, 23)),
        ],
      );

      expect(
        [for (final g in state.groups) g.period],
        [NotificationPeriod.today, NotificationPeriod.earlier],
      );
      expect(state.timeLabel(_item('x', DateTime(2026, 12, 31, 23))), '4일 전');
    });

    test('없는 알림이나 이미 읽은 알림은 저장소에 보내지 않는다', () async {
      final repository = _CountingRepository([_item('read', _now, read: true)]);
      final container = _container(repository);
      await container.read(notificationListViewModelProvider.future);
      final viewModel = container.read(
        notificationListViewModelProvider.notifier,
      );

      await viewModel.markRead('missing');
      await viewModel.markRead('read');
      await viewModel.markAllRead();

      expect(repository.markReadCount, 0);
      expect(repository.markAllCount, 0);
    });
  });

  test('목록은 최신순으로 읽고 칩을 바꿀 수 있다', () async {
    final container = _container(
      SessionNotificationRepository([
        _item('old', DateTime(2026, 11, 30)),
        _item('new', DateTime(2026, 12, 2, 11)),
      ]),
    );

    final state = await container.read(
      notificationListViewModelProvider.future,
    );
    expect(_ids(state.notifications), ['new', 'old']);

    container
        .read(notificationListViewModelProvider.notifier)
        .selectFilter(NotificationCategory.ticket);
    expect(
      container.read(notificationListViewModelProvider).value!.filter,
      NotificationCategory.ticket,
    );
  });

  test('한 줄을 누르면 그 알림만 읽음이 되고 저장소에도 남는다', () async {
    final repository = SessionNotificationRepository([
      _item('a', _now),
      _item('b', _now),
    ]);
    final container = _container(repository);
    await container.read(notificationListViewModelProvider.future);

    await container
        .read(notificationListViewModelProvider.notifier)
        .markRead('a');

    final state = container.read(notificationListViewModelProvider).value!;
    expect([for (final item in state.notifications) item.read], [true, false]);
    final stored = await repository.fetchNotifications();
    expect(stored.firstWhere((item) => item.id == 'a').read, isTrue);
  });

  test('모두 읽음을 겹쳐 눌러도 저장소에는 한 번만 보낸다', () async {
    final repository = _CountingRepository([
      _item('a', _now),
      _item('b', _now),
    ]);
    final container = _container(repository);
    await container.read(notificationListViewModelProvider.future);
    final viewModel = container.read(
      notificationListViewModelProvider.notifier,
    );

    await Future.wait([viewModel.markAllRead(), viewModel.markAllRead()]);

    expect(repository.markAllCount, 1);
    expect(
      container.read(notificationListViewModelProvider).value!.hasUnread,
      isFalse,
    );
  });

  test('dev 예시는 종류마다 하나씩 있다', () {
    final samples = devNotificationSamples(_now);

    expect({
      for (final item in samples) item.kind,
    }, NotificationKind.values.toSet());
  });
}
