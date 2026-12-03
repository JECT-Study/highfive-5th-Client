import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/dto/chat_dto.dart';
import 'package:highfive/features/chat/data/repositories/chat_dto_mapper.dart';

Map<String, Object?> _room(Map<String, Object?> extra) => {
  'chatRoomId': 3,
  'direction': 'RECEIVED',
  'inquiryStatus': 'PENDING',
  'counterpartBand': {'bandId': 2, 'name': '소음공장'},
  'lastActivityAt': '2026-11-29T14:00:00',
  ...extra,
};

void main() {
  test('안 읽은 수는 없으면 null, 0과 양수는 요약에 그대로 싣는다', () {
    int? unreadOf(Map<String, Object?> extra) =>
        chatRoomSummaryOf(ChatRoomSummaryDto.fromJson(_room(extra)))
            .unreadCount;

    expect(unreadOf({}), isNull);
    expect(unreadOf({'unreadCount': null}), isNull);
    expect(unreadOf({'unreadCount': 0}), 0);
    expect(unreadOf({'unreadCount': 3}), 3);
    expect(unreadOf({'unreadCount': 3.0}), 3);
  });

  test('음수·소수·숫자 아닌 안 읽은 수는 모름이 아니라 FormatException이다', () {
    for (final bad in <Object>[-1, 2.5, double.infinity, '3', true]) {
      expect(
        () => ChatRoomSummaryDto.fromJson(_room({'unreadCount': bad})),
        throwsFormatException,
        reason: '$bad',
      );
    }
  });
}
