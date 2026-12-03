import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/chat/data/dto/chat_dto.dart';
import 'package:highfive/features/chat/data/repositories/chat_dto_mapper.dart';
import 'package:highfive/features/chat/models/chat_room_summary.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';

Map<String, Object?> _room(Map<String, Object?> extra) => {
  'chatRoomId': 3,
  'direction': 'RECEIVED',
  'inquiryStatus': 'PENDING',
  'counterpartBand': {'bandId': 2, 'name': '소음공장'},
  'lastActivityAt': '2026-11-29T14:00:00',
  ...extra,
};

void main() {
  test('프로필 문의와 공고 문의가 한 응답에 있어도 각 방의 방향과 참가 상태를 유지한다', () {
    final page = ChatRoomPageDto.fromJson({
      'hasNext': false,
      'content': [
        _room({'inquiryStatus': 'ACCEPTED', 'concertTitle': '합동공연'}),
        for (final (id, direction) in [(4, 'SENT'), (5, 'RECEIVED')])
          _room({
            'chatRoomId': id,
            'direction': direction,
            'inquiryStatus': null,
            'concertTitle': null,
            'unreadCount': id,
          }),
      ],
    });
    final rooms = page.content.map(chatRoomSummaryOf).toList();
    expect(rooms.map((room) => room.id), ['3', '4', '5']);
    expect(rooms.map((room) => room.decision), [
      InquiryDecision.accepted,
      null,
      null,
    ]);
    expect(rooms.map((room) => room.direction), [
      ChatInquiryDirection.received,
      ChatInquiryDirection.sent,
      ChatInquiryDirection.received,
    ]);
    expect(rooms.skip(1).map((room) => room.unreadCount), [4, 5]);
    expect(rooms.first.subtitle, '합동공연');
  });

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
