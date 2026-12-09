import 'dart:async';

import 'package:highfive/features/notifications/data/repositories/notification_repository.dart';
import 'package:highfive/features/notifications/models/app_notification.dart';
import 'package:highfive/features/notifications/models/notification_failure.dart';

/// 2026-12-02 수요일 정오. 이번 주는 11-30 월요일부터다.
final testNow = DateTime(2026, 12, 2, 12);

AppNotification testNotification(
  int id, {
  DateTime? receivedAt,
  NotificationCategory category = NotificationCategory.inquiry,
  NotificationTarget? target,
  bool read = false,
}) => AppNotification(
  id: id,
  category: category,
  title: '제목 $id',
  message: '알림 $id',
  receivedAt: receivedAt ?? testNow,
  target: target,
  read: read,
);

/// 서버 대역. [items]는 최신순이고 페이지는 [NotificationRepository.pageSize]씩 자른다.
/// 실패·응답 시점·호출 기록을 테스트가 정한다.
class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository([Iterable<AppNotification> items = const []])
    : items = [...items];

  final List<AppNotification> items;

  /// 읽은 페이지 번호 차례.
  final fetchedPages = <int>[];
  final markReadIds = <int>[];
  var markAllCount = 0;
  var unreadCountCalls = 0;

  /// 다음 목록 요청들이 차례로 던질 오류.
  final fetchErrors = <Object>[];
  Object? markReadError;
  Object? markAllError;
  Object? unreadCountError;

  /// 있으면 그 페이지 응답을 테스트가 풀 때까지 붙잡는다.
  final pageGates = <int, Completer<void>>{};
  Completer<void>? markAllGate;
  final _readChanges = StreamController<void>.broadcast(sync: true);

  @override
  Stream<void> get readChanges => _readChanges.stream;

  @override
  Future<NotificationPage> fetchNotifications({required int page}) async {
    fetchedPages.add(page);
    await pageGates[page]?.future;
    if (fetchErrors.isNotEmpty) throw fetchErrors.removeAt(0);
    const size = NotificationRepository.pageSize;
    final start = (page - 1) * size;
    return (
      items: items.skip(start).take(size).toList(),
      hasNext: start + size < items.length,
    );
  }

  @override
  Future<int> fetchUnreadCount() async {
    unreadCountCalls++;
    if (unreadCountError case final error?) throw error;
    return items.where((item) => !item.read).length;
  }

  @override
  Future<void> markRead(int id) async {
    markReadIds.add(id);
    if (markReadError case final error?) throw error;
    final index = items.indexWhere((item) => item.id == id);
    if (index == -1) {
      throw const NotificationFailure(
        NotificationFailureReason.notificationMissing,
      );
    }
    items[index] = items[index].copyWith(read: true);
    _readChanges.add(null);
  }

  @override
  Future<void> markAllRead() async {
    markAllCount++;
    await markAllGate?.future;
    if (markAllError case final error?) throw error;
    for (var i = 0; i < items.length; i++) {
      items[i] = items[i].copyWith(read: true);
    }
    _readChanges.add(null);
  }
}
