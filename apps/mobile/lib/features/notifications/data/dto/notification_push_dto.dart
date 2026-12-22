import '../../models/app_notification.dart';
import 'notification_dto.dart';

/// 서버 푸시의 `data` (BE 알림 연동 가이드 3-1).
///
/// FCM 규칙대로 값은 모두 문자열이다. 이동 대상이 없는 알림(예: 공연 삭제)은 `targetType`·`targetId` 키가 없다.
/// `notificationId`는 알림 목록의 `id`다. 목록에 쌓이지 않는 새 채팅 메시지에는 없다.
class NotificationPushDto {
  const NotificationPushDto({
    this.notificationId,
    this.target,
    this.isChatMessage = false,
  });

  /// 숫자가 아니거나 모르는 값은 없는 것으로 본다. 그러면 누를 때 알림 화면을 연다.
  factory NotificationPushDto.fromData(Map<String, Object?> data) {
    final type = switch (data['targetType']) {
      'BAND' => NotificationTargetTypeDto.band,
      'CHAT_ROOM' => NotificationTargetTypeDto.chatRoom,
      'CONCERT' => NotificationTargetTypeDto.concert,
      'TICKET_APPLICATION' => NotificationTargetTypeDto.ticketApplication,
      _ => null,
    };
    final targetId = _id(data['targetId']);
    return NotificationPushDto(
      notificationId: _id(data['notificationId']),
      isChatMessage: data['type'] == 'CHAT_MESSAGE',
      target: type == null || targetId == null
          ? null
          : (
              type: type.toModel(switch (data['type']) {
                final String type => type,
                _ => null,
              }),
              id: targetId,
            ),
    );
  }

  final int? notificationId;
  final NotificationTarget? target;
  final bool isChatMessage;

  /// 새 메시지와 문의 수락 등 모두 채팅방을 가리킬 수 있다.
  int? get chatRoomId => switch (target) {
    (type: NotificationTargetType.chatRoom, id: final id) when id > 0 => id,
    _ => null,
  };

  static int? _id(Object? value) => switch (value) {
    final String text => int.tryParse(text),
    final int number => number,
    _ => null,
  };
}
