import '../../models/app_notification.dart';

/// 알림 화면 목록의 계약.
///
/// 명세 없음: 목록·읽음 API가 아직 없어 메모리 구현([SessionNotificationRepository])만 있다.
/// API가 생기면 Service를 붙인 구현을 만들고 `app/di.dart`의 등록만 바꾼다.
abstract interface class NotificationRepository {
  /// 받은 알림 전체를 최신순으로.
  Future<List<AppNotification>> fetchNotifications();

  Future<void> markRead(String id);

  /// 상단 "모두 읽음".
  Future<void> markAllRead();
}

/// 앱이 켜져 있는 동안만 알림을 들고 있는 메모리 구현. 네트워크·저장소를 쓰지 않는다.
///
/// 기본 앱은 빈 목록으로 시작하고, dev 예시는 [initial]에 합성 알림을 넣는다.
class SessionNotificationRepository implements NotificationRepository {
  SessionNotificationRepository([Iterable<AppNotification> initial = const []])
    : _items = [...initial];

  final List<AppNotification> _items;

  @override
  Future<List<AppNotification>> fetchNotifications() async =>
      [..._items]..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));

  @override
  Future<void> markRead(String id) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index != -1) _items[index] = _items[index].markRead();
  }

  @override
  Future<void> markAllRead() async {
    for (var i = 0; i < _items.length; i++) {
      _items[i] = _items[i].markRead();
    }
  }
}
