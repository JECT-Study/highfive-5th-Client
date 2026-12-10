import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/chat/data/dto/chat_dto.dart';
import 'package:highfive/features/chat/data/repositories/chat_dto_mapper.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/chat_room_summary.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';

import '../chat_api_stub.dart';

Map<String, Object?> _room(Map<String, Object?> extra) => {
  'chatRoomId': 3,
  'direction': 'RECEIVED',
  'inquiryStatus': 'PENDING',
  'counterpartBand': {'bandId': 2, 'name': '소음공장'},
  'lastActivityAt': '2026-11-29T14:00:00',
  ...extra,
};

void main() {
  test('공연방은 문의 밴드 없이도 서버의 라인업 순서로 참여 팀을 읽는다', () {
    final detail = ChatRoomDetailDto.fromJson({
      ...chatDetailJson(),
      'type': 'CONCERT',
      'inquiryStatus': null,
      'targetBand': null,
      'inquirerBand': null,
      'recruitPostId': null,
      'canLeave': false,
      'participantBands': [
        {'bandId': 9, 'name': '아홉'},
        {'bandId': 4, 'name': null},
        {'bandId': 7, 'name': '일곱'},
      ],
    });
    expect(chatRoomKindOf(detail.type), ChatRoomKind.performance);
    final teams = chatTeamsOf(detail);
    expect(teams.map((team) => team.id), ['9', '4', '7']);
    expect(teams[1].name, isNotEmpty);
    expect(chatCanLeave(detail.type, detail.canLeave), isFalse);
  });

  test('공연방 이름은 공연 제목이고 나가기는 서버가 허용해야 가능하다', () {
    for (final permitted in [null, false, true]) {
      final room = chatRoomSummaryOf(
        ChatRoomSummaryDto.fromJson(
          _room({
            'type': 'CONCERT',
            'direction': null,
            'counterpartBand': null,
            'inquiryStatus': null,
            'concertTitle': '연말 공연',
            'canLeave': ?permitted,
            'lastMessage': {'type': 'SYSTEM', 'systemType': 'LEADER_CHANGED'},
          }),
        ),
      );
      expect(room.kind, ChatRoomKind.performance);
      expect(room.name, '연말 공연');
      expect(room.direction, isNull);
      expect(room.decision, isNull);
      expect(room.canLeave, permitted == true);
      expect(room.lastMessage, isNotEmpty);
    }
  });

  test('이전 문의 응답은 양쪽 밴드로 명단을 구성하고 나가기를 유지한다', () {
    final oldDetail = chatDetailJson()..remove('type');
    final detail = ChatRoomDetailDto.fromJson(oldDetail);
    expect(chatRoomKindOf(detail.type), ChatRoomKind.inquiry);
    expect(chatTeamsOf(detail).map((team) => team.id), ['3', '2']);
    expect(chatCanLeave(detail.type, detail.canLeave), isTrue);
    expect(
      chatRoomSummaryOf(ChatRoomSummaryDto.fromJson(_room({}))).canLeave,
      isTrue,
    );
  });

  test('메시지함의 알림 설정은 서버 값을 따르고 없으면 켜진 방이다', () {
    for (final muted in [null, false, true]) {
      final room = chatRoomSummaryOf(
        ChatRoomSummaryDto.fromJson(_room({'muted': ?muted})),
      );
      expect(room.muted, muted == true);
    }
  });

  test('보낸 팀은 senderBands를 따르고, 없던 이전 응답은 senderBandId 하나다', () {
    final both = chatMessageOf(
      ChatMessageDto.fromJson({
        ...chatMessageJson(10, bandId: 4),
        'senderBands': [
          {'bandId': 9, 'name': '아홉'},
          {'bandId': 4, 'name': '넷'},
        ],
      }),
    );
    expect(both.teamIds, ['9', '4']);
    expect(both.teamId, '9');

    final legacy = chatMessageOf(
      ChatMessageDto.fromJson(chatMessageJson(11, bandId: 4)),
    );
    expect(legacy.teamIds, ['4']);

    final system = chatMessageOf(
      ChatMessageDto.fromJson({
        ...chatMessageJson(12, systemType: 'ACCEPTED'),
        'senderBandId': null,
        'senderBands': <Object?>[],
      }),
    );
    expect(system.teamIds, isEmpty);
  });

  test('CHAT_014는 상대가 나간 방이고 삭제된 CHAT_005는 표에 없다', () {
    ChatFailure? of(String code) =>
        chatFailureOf(ApiException(statusCode: 409, code: code));
    expect(of('CHAT_014'), ChatFailure.counterpartLeft);
    expect(of('CHAT_005'), isNull);
  });

  test('공연 대표자 변경은 대상 팀과 새 대표자 닉네임을 표시한다', () {
    final dto = ChatMessageDto.fromJson({
      ...chatMessageJson(12, systemType: 'LEADER_CHANGED'),
      'senderBandId': null,
      'subjectUserId': 7,
      'subjectBandId': 4,
      'subjectNickname': '새리더',
    });
    const teams = [
      InquiryTeam(id: '9', name: '아홉'),
      InquiryTeam(id: '4', name: '넷'),
    ];
    expect(dto.subjectUserId, 7);
    expect(dto.subjectBandId, 4);
    expect(dto.subjectNickname, '새리더');
    final message = chatMessageOf(dto, concertTeams: teams);
    expect(message.kind, ChatMessageKind.handover);
    expect(message.text, allOf(contains('넷'), contains('새리더')));
    expect(message.text, isNot(contains('아홉')));
    final inquiryMessage = chatMessageOf(dto);
    expect(inquiryMessage.text, contains('새리더'));
    expect(inquiryMessage.text, isNot(contains('넷')));
  });

  test('문의에 필수인 양측 팀·상대 팀·방향이 누락되면 형식 오류다', () {
    for (final field in ['targetBand', 'inquirerBand']) {
      final detail = ChatRoomDetailDto.fromJson({
        ...chatDetailJson(),
        field: null,
      });
      expect(() => inquiryTargetOf(detail), throwsFormatException);
    }
    for (final field in ['direction', 'counterpartBand']) {
      final summary = ChatRoomSummaryDto.fromJson(_room({field: null}));
      expect(() => chatRoomSummaryOf(summary), throwsFormatException);
    }
  });

  test('대표자 이름 누락과 알 수 없는 시스템 알림도 표시할 수 있다', () {
    final handover = chatMessageOf(
      ChatMessageDto.fromJson(
        chatMessageJson(12, systemType: 'LEADER_CHANGED'),
      ),
    );
    expect(handover.kind, ChatMessageKind.handover);
    expect(handover.text, isNotEmpty);
    expect(handover.text, isNot(contains('null')));

    final unknown = chatMessageOf(
      ChatMessageDto.fromJson(chatMessageJson(13, systemType: 'FUTURE_EVENT')),
    );
    expect(unknown.kind, ChatMessageKind.system);
    expect(unknown.text, isNotEmpty);
  });

  test('읽음 위치·참가 결정·나가기 오류는 원인에 맞는 실패 상태로 변환한다', () {
    for (final (code, failure) in [
      ('CHAT_007', ChatFailure.invalidReadPosition),
      ('CHAT_008', ChatFailure.notAnswerable),
      ('CHAT_009', ChatFailure.concertNotEnded),
    ]) {
      expect(chatFailureOf(ApiException(statusCode: 400, code: code)), failure);
    }
  });

  test('신고·차단·금지어 오류는 원인에 맞는 실패 상태로 변환한다', () {
    for (final (code, failure) in [
      ('CHAT_010', ChatFailure.notBlockable),
      ('CHAT_011', ChatFailure.notBlockable),
      ('CHAT_012', ChatFailure.blockedByMe),
      ('CHAT_013', ChatFailure.blockedByCounterpart),
      ('MODERATION_001', ChatFailure.forbiddenWord),
      ('REPORT_001', ChatFailure.reportDetailRequired),
    ]) {
      expect(chatFailureOf(ApiException(statusCode: 400, code: code)), failure);
    }
  });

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
