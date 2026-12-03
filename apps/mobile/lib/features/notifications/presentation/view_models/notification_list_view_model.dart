import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/app_notification.dart';
import '../providers/notification_providers.dart';

/// 알림 화면의 상태. 목록을 읽어 칩으로 거르고 `오늘 · 이번 주 · 이전`으로 묶는다.
///
/// Riverpod 자동 재시도는 끈다. 실패하면 바로 안내하고 사용자가 "다시 시도"를 누른다.
final notificationListViewModelProvider =
    AsyncNotifierProvider.autoDispose<
      NotificationListViewModel,
      NotificationListState
    >(
      NotificationListViewModel.new,
      retry: (_, _) => null,
      dependencies: [notificationRepositoryProvider, notificationClockProvider],
    );

/// 목록 위 날짜 묶음 머리글.
///
/// 명세 없음: Figma는 `오늘 · 이번 주`만 보인다. 그보다 오래된 알림은 `이전`에 둔다.
/// 이번 주는 기기 날짜 기준 월요일부터다.
enum NotificationPeriod {
  today('오늘'),
  thisWeek('이번 주'),
  earlier('이전');

  const NotificationPeriod(this.label);
  final String label;
}

typedef NotificationGroup = ({
  NotificationPeriod period,
  List<AppNotification> items,
});

class NotificationListState {
  const NotificationListState({
    required this.notifications,
    required this.now,
    this.filter,
  });

  /// 받은 알림 전체 (최신순).
  final List<AppNotification> notifications;

  /// 묶음과 "방금" 같은 시간 글자를 계산할 지금 시각.
  final DateTime now;

  /// 고른 칩. null이면 전체.
  final NotificationCategory? filter;

  bool get isEmpty => notifications.isEmpty;

  bool get hasUnread => notifications.any((item) => !item.read);

  /// 고른 칩에 맞는 알림을 날짜 묶음으로. 빈 묶음은 뺀다.
  List<NotificationGroup> get groups {
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final byPeriod = {
      for (final p in NotificationPeriod.values) p: <AppNotification>[],
    };
    for (final item in notifications) {
      if (filter != null && item.kind.category != filter) continue;
      final at = item.receivedAt.toLocal();
      final day = DateTime(at.year, at.month, at.day);
      final period = !day.isBefore(today)
          ? NotificationPeriod.today
          : !day.isBefore(weekStart)
          ? NotificationPeriod.thisWeek
          : NotificationPeriod.earlier;
      byPeriod[period]!.add(item);
    }
    return [
      for (final MapEntry(key: period, value: items) in byPeriod.entries)
        if (items.isNotEmpty) (period: period, items: List.unmodifiable(items)),
    ];
  }

  /// 줄 오른쪽 시간 (Figma `방금`).
  ///
  /// 명세 없음: 1분 안 `방금`, 1시간 안 `N분 전`, 오늘 `N시간 전`, 그 뒤 `N일 전`(7일 미만), 그 뒤 `M월 D일`.
  String timeLabel(AppNotification item) {
    final at = item.receivedAt.toLocal();
    final elapsed = now.difference(at);
    if (elapsed.inMinutes < 1) return '방금';
    if (elapsed.inHours < 1) return '${elapsed.inMinutes}분 전';
    final today = DateTime(now.year, now.month, now.day);
    final days = today.difference(DateTime(at.year, at.month, at.day)).inDays;
    if (days == 0) return '${elapsed.inHours}시간 전';
    if (days < 7) return '$days일 전';
    return '${at.month}월 ${at.day}일';
  }

  NotificationListState copyWith({
    List<AppNotification>? notifications,
    NotificationCategory? Function()? filter,
  }) => NotificationListState(
    notifications: notifications ?? this.notifications,
    now: now,
    filter: filter == null ? this.filter : filter(),
  );
}

class NotificationListViewModel extends AsyncNotifier<NotificationListState> {
  var _markingAll = false;

  @override
  Future<NotificationListState> build() async {
    final repository = ref.watch(notificationRepositoryProvider);
    final now = ref.watch(notificationClockProvider);
    // 새 푸시가 오면 고른 칩은 그대로 두고 목록만 다시 읽는다.
    final changes = repository.changes.listen((_) async {
      final latest = await repository.fetchNotifications();
      final current = ref.mounted ? state.value : null;
      if (current == null) return;
      state = AsyncData(
        current.copyWith(notifications: List.unmodifiable(latest)),
      );
    });
    ref.onDispose(changes.cancel);
    final notifications = await repository.fetchNotifications();
    return NotificationListState(
      notifications: List.unmodifiable(notifications),
      now: now(),
    );
  }

  /// 칩 누르기. null이면 전체.
  void selectFilter(NotificationCategory? category) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(filter: () => category));
  }

  /// 알림 한 줄을 누르면 읽음으로 바꾼다.
  Future<void> markRead(String id) async {
    final current = state.value;
    if (current == null) return;
    final target = current.notifications.where((item) => item.id == id);
    if (target.isEmpty || target.first.read) return;
    await ref.read(notificationRepositoryProvider).markRead(id);
    if (!ref.mounted) return;
    final latest = state.value ?? current;
    state = AsyncData(
      latest.copyWith(
        notifications: List.unmodifiable([
          for (final item in latest.notifications)
            item.id == id ? item.markRead() : item,
        ]),
      ),
    );
  }

  /// 상단 "모두 읽음". 누르는 동안 다시 눌러도 한 번만 처리한다.
  Future<void> markAllRead() async {
    final current = state.value;
    if (_markingAll || current == null || !current.hasUnread) return;
    _markingAll = true;
    try {
      await ref.read(notificationRepositoryProvider).markAllRead();
      if (!ref.mounted) return;
      final latest = state.value ?? current;
      state = AsyncData(
        latest.copyWith(
          notifications: List.unmodifiable([
            for (final item in latest.notifications) item.markRead(),
          ]),
        ),
      );
    } finally {
      _markingAll = false;
    }
  }

  /// "다시 시도".
  void refresh() => ref.invalidateSelf();
}
