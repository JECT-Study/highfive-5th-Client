import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/push/push_service.dart';
import 'package:highfive/features/notifications/data/repositories/notification_repository.dart';
import 'package:highfive/features/notifications/models/app_notification.dart';

final _now = DateTime(2026, 12, 2, 12);

void main() {
  group('notificationFromPush', () {
    test('data.type이 종류 이름이면 그 종류, 본문은 notification.body다', () {
      final item = notificationFromPush(
        const PushMessage(
          title: '티켓',
          body: '환불 요청이 들어왔어요.',
          data: {'type': 'ticketCanceled', 'notificationId': 'n-9'},
        ),
        _now,
      );

      expect(item.id, 'n-9');
      expect(item.kind, NotificationKind.ticketCanceled);
      expect(item.message, '환불 요청이 들어왔어요.');
      expect(item.read, isFalse);
    });

    test('모르는 종류는 공지로, ID가 없으면 받은 때로 만든다', () {
      final item = notificationFromPush(
        const PushMessage(title: '제목만', data: {'type': 'unknown'}),
        _now,
      );

      expect(item.kind, NotificationKind.notice);
      expect(item.message, '제목만');
      expect(item.id, startsWith('push-'));
    });
  });

  test('같은 ID의 푸시는 한 번만 넣고, 넣으면 changes로 알린다', () async {
    final repository = SessionNotificationRepository();
    var changes = 0;
    final subscription = repository.changes.listen((_) => changes++);
    addTearDown(subscription.cancel);
    const message = PushMessage(body: '새 공지', data: {'notificationId': 'a'});

    await repository.receive(message, _now);
    await repository.receive(message, _now);
    await Future<void>.delayed(Duration.zero);

    expect(await repository.fetchNotifications(), hasLength(1));
    expect(changes, 1);
  });
}
