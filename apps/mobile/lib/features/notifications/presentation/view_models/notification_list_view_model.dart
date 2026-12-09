import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/notification_repository.dart';
import '../../models/app_notification.dart';
import '../../models/notification_failure.dart';
import '../providers/notification_providers.dart';

/// 알림 화면의 상태. 서버 목록을 페이지로 읽어 칩으로 거르고 `오늘 · 이번 주 · 이전`으로 묶는다.
///
/// Riverpod 자동 재시도는 끈다. 첫 페이지가 실패하면 바로 안내하고 사용자가 "다시 시도"를 누른다.
final notificationListViewModelProvider =
    AsyncNotifierProvider.autoDispose<
      NotificationListViewModel,
      NotificationListState
    >(
      NotificationListViewModel.new,
      retry: (_, _) => null,
      dependencies: [
        notificationRepositoryProvider,
        notificationClockProvider,
        notificationRevisionProvider,
        notificationUnreadCountProvider,
      ],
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

/// 화면이 한 번 띄우는 안내.
enum NotificationListNotice {
  /// "모두 읽음"을 서버에 반영하지 못했다.
  markAllFailed,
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
    this.hasNext = false,
    this.loadingMore = false,
    this.loadMoreFailed = false,
    this.notice,
  });

  /// 지금까지 읽은 알림 (최신순).
  final List<AppNotification> notifications;

  /// 묶음과 "방금" 같은 시간 글자를 계산할 지금 시각.
  final DateTime now;

  /// 고른 칩. null이면 전체.
  final NotificationCategory? filter;

  /// 서버에 다음 페이지가 있다. 목록 끝이 보이면 [NotificationListViewModel.loadMore]가 읽는다.
  final bool hasNext;

  /// 다음 페이지를 읽는 중이다.
  final bool loadingMore;

  /// 다음 페이지를 읽지 못했다. 목록 끝에 `더 불러오기`가 보인다.
  final bool loadMoreFailed;

  /// 화면이 한 번 띄우고 [NotificationListViewModel.noticeShown]을 부른다.
  final NotificationListNotice? notice;

  bool get isEmpty => notifications.isEmpty && !hasNext;

  /// 읽은 알림 중 안 읽은 것이 있는지. 다음 페이지에 있을 수 있어 그때도 "모두 읽음"을 켠다.
  bool get hasUnread => hasNext || notifications.any((item) => !item.read);

  /// 고른 칩에 맞는 알림을 날짜 묶음으로. 빈 묶음은 뺀다.
  List<NotificationGroup> get groups {
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final byPeriod = {
      for (final p in NotificationPeriod.values) p: <AppNotification>[],
    };
    for (final item in notifications) {
      if (filter != null && item.category != filter) continue;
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
    DateTime? now,
    NotificationCategory? Function()? filter,
    bool? hasNext,
    bool? loadingMore,
    bool? loadMoreFailed,
    NotificationListNotice? Function()? notice,
  }) => NotificationListState(
    notifications: notifications ?? this.notifications,
    now: now ?? this.now,
    filter: filter == null ? this.filter : filter(),
    hasNext: hasNext ?? this.hasNext,
    loadingMore: loadingMore ?? this.loadingMore,
    loadMoreFailed: loadMoreFailed ?? this.loadMoreFailed,
    notice: notice == null ? this.notice : notice(),
  );
}

class NotificationListViewModel extends AsyncNotifier<NotificationListState> {
  var _markingAll = false;

  /// 읽음을 보내는 중인 알림. 같은 줄을 빠르게 두 번 눌러도 한 번만 보낸다.
  final _reading = <int>{};

  /// 첫 페이지 요청 번호. 늦게 온 이전 응답(다음 페이지 포함)이 새 목록을 덮지 않게 한다.
  var _loadId = 0;

  @override
  Future<NotificationListState> build() async {
    final repository = ref.watch(notificationRepositoryProvider);
    final now = ref.watch(notificationClockProvider);
    // 앱을 켜 둔 동안 푸시가 오면 고른 칩은 그대로 두고 첫 페이지를 다시 읽는다.
    ref.listen(notificationRevisionProvider, (_, _) => reload());
    // 진행 중인 다시 읽기·다음 페이지 응답은 버린다.
    ++_loadId;
    final page = await repository.fetchNotifications(page: 1);
    return NotificationListState(
      notifications: List.unmodifiable(page.items),
      hasNext: page.hasNext,
      now: now(),
    );
  }

  /// 칩 누르기. null이면 전체.
  void selectFilter(NotificationCategory? category) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(filter: () => category));
  }

  /// 당겨서 새로고침·새 푸시. 칩은 그대로 두고 첫 페이지부터 다시 읽는다.
  /// 실패하면 보던 목록을 그대로 둔다 (첫 화면 실패는 [refresh]가 맡는다).
  Future<void> reload() async {
    final current = state.value;
    if (current == null) return;
    final loadId = ++_loadId;
    try {
      final page = await ref
          .read(notificationRepositoryProvider)
          .fetchNotifications(page: 1);
      if (!ref.mounted || loadId != _loadId) return;
      // 당겨서 새로고침이면 종 점도 맞춘다.
      ref.invalidate(notificationUnreadCountProvider);
      final latest = state.value ?? current;
      state = AsyncData(
        latest.copyWith(
          notifications: List.unmodifiable(page.items),
          hasNext: page.hasNext,
          loadingMore: false,
          loadMoreFailed: false,
          now: ref.read(notificationClockProvider)(),
        ),
      );
    } catch (error) {
      if (!ref.mounted || loadId != _loadId) return;
      if (kDebugMode) debugPrint('[NotificationList] 다시 읽기 실패: $error');
      // 버린 다음 페이지 응답의 표시는 끈다.
      final latest = state.value;
      if (latest != null && latest.loadingMore) {
        state = AsyncData(latest.copyWith(loadingMore: false));
      }
    }
  }

  /// 목록 끝이 보였다. 읽는 중이거나 더 없으면 무시한다.
  /// 실패한 뒤에는 다시 보내지 않고 [retryLoadMore](`더 불러오기`)를 기다린다.
  Future<void> loadMore() async {
    if (state.value?.loadMoreFailed ?? true) return;
    await _loadMore();
  }

  /// `더 불러오기`: 읽지 못한 다음 페이지를 다시 읽는다.
  Future<void> retryLoadMore() => _loadMore();

  /// 새 알림이 앞에 쌓이면 서버 목록이 뒤로 밀려 `지금 개수 / 페이지 크기 + 1`에 이미 본 알림이 섞인다.
  /// 겹친 알림은 빼고, 건너뛰는 알림은 없다.
  Future<void> _loadMore() async {
    final current = state.value;
    if (current == null || !current.hasNext || current.loadingMore) return;
    final loadId = _loadId;
    final page =
        current.notifications.length ~/ NotificationRepository.pageSize + 1;
    state = AsyncData(
      current.copyWith(loadingMore: true, loadMoreFailed: false),
    );
    try {
      final result = await ref
          .read(notificationRepositoryProvider)
          .fetchNotifications(page: page);
      if (!ref.mounted || loadId != _loadId) return;
      final latest = state.value ?? current;
      final known = {for (final item in latest.notifications) item.id};
      state = AsyncData(
        latest.copyWith(
          notifications: List.unmodifiable([
            ...latest.notifications,
            for (final item in result.items)
              if (!known.contains(item.id)) item,
          ]),
          hasNext: result.hasNext,
          loadingMore: false,
        ),
      );
    } catch (error) {
      if (!ref.mounted || loadId != _loadId) return;
      if (kDebugMode) debugPrint('[NotificationList] 다음 페이지 실패: $error');
      final latest = state.value ?? current;
      state = AsyncData(
        latest.copyWith(loadingMore: false, loadMoreFailed: true),
      );
    }
  }

  /// 알림 한 줄을 누르면 먼저 읽음으로 보이고 서버에 보낸다. 이동은 화면이 한다.
  /// 서버에 없는 알림(`NOTIFICATION_001`)이면 목록에서 빼고, 그 밖의 실패면 안 읽음으로 되돌린다.
  Future<void> markRead(int id) async {
    final current = state.value;
    if (current == null || _reading.contains(id)) return;
    final target = current.notifications.where((item) => item.id == id);
    if (target.isEmpty || target.first.read) return;
    _reading.add(id);
    _setRead(id, read: true);
    try {
      await ref.read(notificationRepositoryProvider).markRead(id);
      if (ref.mounted) ref.invalidate(notificationUnreadCountProvider);
    } catch (error) {
      if (!ref.mounted) return;
      if (kDebugMode) debugPrint('[NotificationList] 읽음 실패: $error');
      final missing =
          error is NotificationFailure &&
          error.reason == NotificationFailureReason.notificationMissing;
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData(
        latest.copyWith(
          notifications: List.unmodifiable([
            for (final item in latest.notifications)
              if (item.id != id)
                item
              else if (!missing)
                item.copyWith(read: false),
          ]),
        ),
      );
    } finally {
      _reading.remove(id);
    }
  }

  /// 상단 "모두 읽음". 누르는 동안 다시 눌러도 한 번만 처리한다.
  /// 실패하면 목록은 그대로 두고 안내를 띄운다.
  Future<void> markAllRead() async {
    final current = state.value;
    if (_markingAll || current == null || !current.hasUnread) return;
    _markingAll = true;
    try {
      await ref.read(notificationRepositoryProvider).markAllRead();
      if (!ref.mounted) return;
      ref.invalidate(notificationUnreadCountProvider);
      final latest = state.value ?? current;
      state = AsyncData(
        latest.copyWith(
          notifications: List.unmodifiable([
            for (final item in latest.notifications) item.copyWith(read: true),
          ]),
        ),
      );
    } catch (error) {
      if (!ref.mounted) return;
      if (kDebugMode) debugPrint('[NotificationList] 모두 읽음 실패: $error');
      final latest = state.value ?? current;
      state = AsyncData(
        latest.copyWith(notice: () => NotificationListNotice.markAllFailed),
      );
    } finally {
      _markingAll = false;
    }
  }

  /// 안내를 띄웠다.
  void noticeShown() {
    final current = state.value;
    if (current == null || current.notice == null) return;
    state = AsyncData(current.copyWith(notice: () => null));
  }

  /// "다시 시도".
  void refresh() => ref.invalidateSelf();

  void _setRead(int id, {required bool read}) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        notifications: List.unmodifiable([
          for (final item in current.notifications)
            item.id == id ? item.copyWith(read: read) : item,
        ]),
      ),
    );
  }
}
