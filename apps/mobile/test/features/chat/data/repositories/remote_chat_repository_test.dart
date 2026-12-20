import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/chat/data/repositories/remote_chat_repository.dart';
import 'package:highfive/features/chat/data/services/chat_service.dart';
import 'package:highfive/features/chat/models/chat_inbox_item.dart';
import 'package:highfive/features/chat/models/chat_report_reason.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/models/chat_room_summary.dart';
import 'package:highfive/features/chat/models/inquiry_decision.dart';

import '../chat_api_stub.dart';

const _detail = 'GET /api/v1/chat-rooms/3';
const _messages = 'GET /api/v1/chat-rooms/3/messages';
const _send = 'POST /api/v1/chat-rooms/3/messages';
const _inbox = 'GET /api/v1/chat-rooms';
const _hideRoom = 'POST /api/v1/chat-rooms/3/leave';
const _inquiry = 'POST /api/v1/chat-rooms/inquiries';
const _topic = '/topic/chat-rooms/3';
const _read = 'PATCH /api/v1/chat-rooms/3/read';
const _byConcert = 'GET /api/v1/chat-rooms/concerts/7';

Matcher _fails(ChatFailure reason) => throwsA(
  isA<ChatException>().having((error) => error.reason, 'reason', reason),
);

Map<String, Object?> _summaryJson(
  int id, {
  String direction = 'RECEIVED',
  String status = 'PENDING',
  Map<String, Object?>? lastMessage,
}) => {
  'chatRoomId': id,
  'type': 'INQUIRY',
  'direction': direction,
  'inquiryStatus': status,
  'concertId': 7,
  'concertTitle': 'Loud Sunday',
  'counterpartBand': {'bandId': 2, 'name': '소음공장'},
  'lastMessage': lastMessage,
  'lastActivityAt': '2026-11-29T14:00:00',
};

Map<String, Object?> _inboxJson(
  List<Map<String, Object?>> rooms, {
  bool hasNext = false,
}) => {'content': rooms, 'hasNext': hasNext};

Map<String, Object?> _concertDetail({bool canWrite = true}) => {
  ...chatDetailJson(myBandIds: [5, 2], canWrite: canWrite),
  'type': 'CONCERT',
  'targetBand': null,
  'inquirerBand': null,
  'recruitPostId': null,
  'inquiryStatus': null,
  'canLeave': false,
  'participantBands': [
    {'bandId': 3, 'name': '오프비트'},
    {'bandId': 5, 'name': '북극성'},
    {'bandId': 2, 'name': '소음공장'},
  ],
};

Map<String, Object?> _leaderChanged(int id) => {
  ...chatMessageJson(id, systemType: 'LEADER_CHANGED'),
  'senderBandId': null,
  'subjectBandId': 5,
  'subjectUserId': 42,
  'subjectNickname': '새리더',
};

void main() {
  late ChatApiStub api;
  late FakeChatSocket socket;
  late HeldDelays delays;
  late SessionExpiry expiry;
  late String token;
  late RemoteChatRepository repository;

  setUp(() {
    api = ChatApiStub();
    socket = FakeChatSocket();
    delays = HeldDelays();
    expiry = SessionExpiry();
    token = 'token-1';
    repository = RemoteChatRepository(
      service: ChatService(chatTestDio(api)),
      myBands: chatTestMemberships(api),
      socket: socket,
      readAccessToken: () async => token,
      expiry: expiry,
      delay: delays.call,
    );
  });
  tearDown(() => repository.dispose());

  /// 다음 스냅샷. 오지 않으면 시간 초과로 실패한다.
  Future<T> next<T>(StreamIterator<T> events) async {
    expect(await events.moveNext().timeout(chatTestTimeout), isTrue);
    return events.current;
  }

  /// 방 3에 들어가 첫 스냅샷을 받는다. 소켓은 아직 연결 전이다.
  Future<(StreamIterator<ChatRoom>, ChatRoom)> enter() async {
    final events = StreamIterator(repository.watchRoom('3'));
    addTearDown(events.cancel);
    return (events, await next(events));
  }

  /// 소켓을 연결하고, 연결 뒤 빈 곳을 채운 스냅샷을 받는다.
  Future<ChatRoom> connect(StreamIterator<ChatRoom> events) async {
    if (socket.tokens.isEmpty) await socket.nextConnect;
    socket.open();
    return next(events);
  }

  group('메시지함', () {
    test('모든 쪽을 받아 방향·상대 밴드·결정 상태를 담는다', () async {
      api
        ..reply(
          _inbox,
          _inboxJson([
            _summaryJson(3, lastMessage: {'type': 'TEXT', 'content': '안녕하세요'}),
          ], hasNext: true),
        )
        ..reply(
          _inbox,
          _inboxJson([_summaryJson(4, direction: 'SENT', status: 'REJECTED')]),
        );

      final rooms = await repository.inbox().first.timeout(chatTestTimeout);

      expect(
        [for (final request in api.requests) request.queryParameters],
        [
          {'page': 1, 'size': 100, 'tab': 'ALL'},
          {'page': 2, 'size': 100, 'tab': 'ALL'},
        ],
      );
      expect(rooms.map((room) => room.id), ['3', '4']);
      expect(rooms.first.kind, ChatRoomKind.inquiry);
      expect(rooms.first.direction, ChatInquiryDirection.received);
      expect(rooms.first.name, '소음공장');
      expect(rooms.first.subtitle, 'Loud Sunday');
      expect(rooms.first.lastMessage, '안녕하세요');
      expect(rooms.first.lastActivityAt, DateTime(2026, 11, 29, 14));
      expect(rooms.first.decision, InquiryDecision.pending);
      expect(rooms.first.unreadCount, isNull);
      expect(rooms.last.direction, ChatInquiryDirection.sent);
      expect(rooms.last.decision, InquiryDecision.rejected);
      expect(rooms.last.lastMessage, isNull);
    });

    test('받은 문의의 지연된 다음 쪽이 보낸 문의 결과와 섞이지 않는다', () async {
      final requested = Completer<void>();
      api.reply(_inbox, _inboxJson([_summaryJson(3)], hasNext: true));
      final held = api.hold(_inbox, requested: requested);
      final received = repository.inbox(tab: ChatInboxTab.received).first;
      await requested.future.timeout(chatTestTimeout);
      api.reply(_inbox, _inboxJson([_summaryJson(9, direction: 'SENT')]));

      final sent = await repository.inbox(tab: ChatInboxTab.sent).first;
      held.complete(_inboxJson([_summaryJson(4)]));

      expect(sent.map((room) => room.id), ['9']);
      expect((await received).map((room) => room.id), ['3', '4']);
      expect(
        [
          for (final request in api.requestsTo(_inbox))
            (request.queryParameters['tab'], request.queryParameters['page']),
        ],
        [('RECEIVED', 1), ('RECEIVED', 2), ('SENT', 1)],
      );
    });

    test('공연 탭은 서버 필터를 쓰고 공연 제목과 나가기 권한을 읽는다', () async {
      final summary = {
        ..._summaryJson(3),
        'type': 'CONCERT',
        'direction': null,
        'counterpartBand': null,
        'inquiryStatus': null,
        'canLeave': false,
      };
      api.reply(_inbox, _inboxJson([summary]));

      final room =
          (await repository.inbox(tab: ChatInboxTab.concert).first).single;

      expect(api.requestsTo(_inbox).single.queryParameters['tab'], 'CONCERT');
      expect(room.kind, ChatRoomKind.performance);
      expect(room.name, summary['concertTitle']);
      expect(room.direction, isNull);
      expect(room.decision, isNull);
      expect(room.canLeave, isFalse);
    });

    test('나가기에 성공하면 현재 탭을 다시 조회하고 같은 방을 링크로 열 수 있다', () async {
      api
        ..reply(_inbox, _inboxJson([_summaryJson(3)]))
        ..reply(_hideRoom, null)
        ..reply(_inbox, _inboxJson([]))
        ..reply(_detail, chatDetailJson())
        ..reply(_messages, chatPageJson([]));
      final events = StreamIterator(
        repository.inbox(tab: ChatInboxTab.received),
      );
      addTearDown(events.cancel);
      expect((await next(events)).single.id, '3');

      await repository.leaveRoom('3');

      expect(await next(events), isEmpty);
      expect(api.requestsTo(_hideRoom).single.data, isNull);
      expect(api.requestsTo(_inbox).last.queryParameters['tab'], 'RECEIVED');
      final (_, room) = await enter();
      expect(room.id, '3');
    });

    test('나가기 실패는 목록과 방 권한을 보존하고 다시 시도할 수 있다', () async {
      api
        ..reply(_inbox, _inboxJson([_summaryJson(3)]))
        ..fail(_hideRoom, 403, 'AUTH_005')
        ..reply(_hideRoom, null)
        ..reply(_inbox, _inboxJson([]));
      final events = StreamIterator(repository.inbox());
      addTearDown(events.cancel);
      expect((await next(events)).single.id, '3');

      await expectLater(
        repository.leaveRoom('3'),
        _fails(ChatFailure.forbidden),
      );
      expect(api.requestsTo(_inbox), hasLength(1));
      await repository.leaveRoom('3');
      expect(await next(events), isEmpty);
    });

    test('공연 종료 전 나가기 거부는 재시도 없이 서버 오류를 전달한다', () async {
      api.fail(_hideRoom, 400, 'CHAT_009');
      await expectLater(
        repository.leaveRoom('3'),
        _fails(ChatFailure.concertNotEnded),
      );
      expect(api.requestsTo(_hideRoom), hasLength(1));
    });

    for (final systemType in ['ACCEPTED', 'REJECTED']) {
      test('마지막 메시지가 $systemType 시스템 메시지면 앱이 문구를 만든다', () async {
        api.reply(
          _inbox,
          _inboxJson([
            _summaryJson(
              3,
              lastMessage: {
                'type': 'SYSTEM',
                'systemType': systemType,
                'content': null,
              },
            ),
          ]),
        );

        final rooms = await repository.inbox().first.timeout(chatTestTimeout);

        expect(rooms.single.lastMessage, isNotEmpty);
      });
    }

    test('안 읽은 수는 서버가 준 양수·0과 안 준 경우(null)를 구분한다', () async {
      api.reply(
        _inbox,
        _inboxJson([
          {..._summaryJson(3), 'unreadCount': 3},
          {..._summaryJson(4), 'unreadCount': 0},
          _summaryJson(5),
        ]),
      );

      final rooms = await repository.inbox().first.timeout(chatTestTimeout);

      expect(rooms.map((room) => room.unreadCount), [3, 0, null]);
    });

    test('조회 실패는 빈 목록이 아니라 오류로 알린다', () async {
      api.fail(_inbox, 403, 'AUTH_005');

      await expectLater(
        repository.inbox().first.timeout(chatTestTimeout),
        _fails(ChatFailure.forbidden),
      );
    });

    test('방을 열지 않아도 구독 중인 메시지함에는 첫 문장이 반영된다', () async {
      const first = '함께 공연할까요?';
      api
        ..reply(_inbox, _inboxJson([_summaryJson(3)]))
        ..reply(
          _inbox,
          _inboxJson([
            _summaryJson(3, lastMessage: {'type': 'TEXT', 'content': first}),
          ]),
        );
      final inbox = StreamIterator(repository.inbox());
      addTearDown(inbox.cancel);
      expect((await next(inbox)).single.lastMessage, isNull);
      repository.refreshOpenChats(roomId: 3);
      expect((await next(inbox)).single.lastMessage, first);
      expect(api.requestsTo(_messages), isEmpty);
      await inbox.cancel();
      repository.refreshOpenChats(roomId: 3);
      expect(api.requestsTo(_inbox), hasLength(2));
    });

    test('방에서 나오면 메시지함을 다시 조회한다', () async {
      api
        ..reply(_inbox, _inboxJson([_summaryJson(3)]))
        ..reply(
          _inbox,
          _inboxJson([
            _summaryJson(3, lastMessage: {'type': 'TEXT', 'content': '새 메시지'}),
          ]),
        )
        ..reply(_detail, chatDetailJson())
        ..reply(_messages, chatPageJson([]));
      final inbox = StreamIterator(repository.inbox());
      addTearDown(inbox.cancel);
      expect((await next(inbox)).single.lastMessage, isNull);
      final (room, _) = await enter();

      await room.cancel();

      expect((await next(inbox)).single.lastMessage, '새 메시지');
    });
  });

  group('방 들어가기', () {
    test('공연 바로가기는 공연 ID로 조회하여 새 방을 만들지 않고 서버 방 ID를 반환한다', () async {
      api.reply(_byConcert, _concertDetail());

      expect(await repository.findConcertRoom(7), '3');
      expect(api.requestsTo(_byConcert), hasLength(1));
    });

    test('첫 합류 전 공연방 404는 방 없음으로 표시한다', () async {
      api.fail(_byConcert, 404, 'CHAT_001');
      await expectLater(
        repository.findConcertRoom(7),
        _fails(ChatFailure.roomMissing),
      );
    });

    test('공연방은 문의 대상 없이 참여 팀 순서와 권한을 보존한다', () async {
      api
        ..reply(_detail, _concertDetail())
        ..reply(_messages, chatPageJson([]))
        ..reply(_send, chatMessageJson(11, bandId: 5), status: 201);
      final (_, room) = await enter();

      expect(room.kind, ChatRoomKind.performance);
      expect(room.teams.map((team) => team.id), ['3', '5', '2']);
      expect(room.viewer.teamIds, {'5', '2'});
      expect(room.access.canSend, isTrue);
      expect(room.access.canLeave, isFalse);
      expect(room.access.canDecide, isFalse);
      expect(room.decision, isNull);

      await repository.send('3', '안녕하세요');
      expect(api.requestsTo(_send).single.data, {'content': '안녕하세요'});
    });

    test('최신순으로 받은 메시지를 오래된 순으로 두고 방 권한을 담는다', () async {
      api
        ..reply(
          _detail,
          chatDetailJson(myBandIds: [3], canWrite: false, canAnswer: true),
        )
        ..reply(
          _messages,
          chatPageJson([12, 11, 10], hasNext: true, nextCursor: 10),
        );

      final (_, room) = await enter();

      expect(api.requestsTo(_messages).single.queryParameters, {'size': 30});
      expect(room.id, '3');
      expect(room.kind, ChatRoomKind.inquiry);
      expect(room.messages.map((message) => message.id), ['10', '11', '12']);
      expect(room.messages.first.text, '메시지 10');
      expect(room.messages.first.teamId, '2');
      expect(room.target.postId, '11');
      expect(room.target.concertId, '7');
      expect(room.target.title, 'Loud Sunday');
      expect(room.target.host.name, '오프비트');
      expect(room.target.applicant.name, '소음공장');
      expect(room.viewer.teamIds, {'3'});
      expect(room.isHostSide, isTrue);
      expect(room.isMine(room.messages.first), isFalse);
      expect(room.access.canSend, isFalse);
      expect(room.access.canDecide, isTrue);
      expect(room.decision, InquiryDecision.pending);
      expect(room.hasOlder, isTrue);
      expect(room.unreadCount, 0);
    });

    test('내 밴드가 보낸 메시지를 내 쪽으로 가른다', () async {
      api
        ..reply(_detail, chatDetailJson(myBandIds: [2]))
        ..reply(_messages, {
          'messages': [chatMessageJson(11, bandId: 3), chatMessageJson(10)],
          'hasNext': false,
          'nextCursor': null,
        });

      final (_, room) = await enter();

      expect(room.isHostSide, isFalse);
      expect(room.isMine(room.messages.first), isTrue);
      expect(room.isMine(room.messages.last), isFalse);
    });

    test('이미 수락된 방은 결정을 막고 시스템 메시지 위치에 결과를 고정한다', () async {
      api
        ..reply(_detail, chatDetailJson(status: 'ACCEPTED', canAnswer: true))
        ..reply(_messages, {
          'messages': [
            chatMessageJson(12),
            chatMessageJson(11, systemType: 'ACCEPTED', bandId: 3),
            chatMessageJson(10),
          ],
          'hasNext': false,
          'nextCursor': null,
        });

      final (_, room) = await enter();

      expect(room.decision, InquiryDecision.accepted);
      expect(room.access.canDecide, isFalse);
      expect(room.decisionAfterMessageId, '11');
      expect(room.messages[1].kind, ChatMessageKind.invitation);
      expect(room.messages[1].text, isNotEmpty);
      expect(room.membershipGrant!.concertId, '7');
      expect(room.membershipGrant!.hostTeamId, '3');
      expect(room.membershipGrant!.applicantTeamId, '2');
      expect(await repository.membershipGrant('3'), same(room.membershipGrant));
    });

    test('거절 시스템 메시지는 줄이 아니라 결과 위치로만 쓴다', () async {
      api
        ..reply(_detail, chatDetailJson(status: 'REJECTED'))
        ..reply(_messages, {
          'messages': [chatMessageJson(11, systemType: 'REJECTED', bandId: 3)],
          'hasNext': false,
          'nextCursor': null,
        });

      final (_, room) = await enter();

      expect(room.decision, InquiryDecision.rejected);
      expect(room.messages.single.kind, ChatMessageKind.rejection);
      expect(room.decisionAfterMessageId, '11');
      expect(room.membershipGrant, isNull);
    });

    test('결정된 방의 시스템 메시지를 아직 못 받았으면 결과 위치를 비워 둔다', () async {
      api
        ..reply(_detail, chatDetailJson(status: 'ACCEPTED'))
        ..reply(_messages, chatPageJson([12], hasNext: true, nextCursor: 12));

      final (_, room) = await enter();

      expect(room.decision, InquiryDecision.accepted);
      expect(room.decisionAfterMessageId, isNull);
      expect(room.hasOlder, isTrue);
    });

    for (final (code, status, reason) in [
      ('CHAT_001', 404, ChatFailure.roomMissing),
      ('AUTH_005', 403, ChatFailure.forbidden),
      ('AUTH_001', 401, ChatFailure.sessionEnded),
      ('AUTH_003', 401, ChatFailure.sessionEnded),
    ]) {
      test('방 상세 오류 $code는 $reason 상태가 된다', () async {
        api
          ..fail(_detail, status, code)
          ..reply(_messages, chatPageJson([]));
        final events = StreamIterator(repository.watchRoom('3'));
        addTearDown(events.cancel);

        await expectLater(
          events.moveNext().timeout(chatTestTimeout),
          _fails(reason),
        );
      });
    }

    test('서버에 닿지 못하면 오프라인 상태로 알린다', () async {
      api
        ..offline(_detail)
        ..offline(_messages);
      final events = StreamIterator(repository.watchRoom('3'));
      addTearDown(events.cancel);

      await expectLater(
        events.moveNext().timeout(chatTestTimeout),
        _fails(ChatFailure.offline),
      );
    });

    test('숫자가 아닌 방 id는 요청 없이 없는 방으로 알린다', () async {
      await expectLater(
        repository.watchRoom('fake-room-1').first,
        _fails(ChatFailure.roomMissing),
      );
      expect(api.requests, isEmpty);
    });
  });

  group('이전 메시지', () {
    Future<StreamIterator<ChatRoom>> enterAcceptedRoomWithHistory() async {
      api
        ..reply(_detail, chatDetailJson(status: 'ACCEPTED'))
        ..reply(_messages, chatPageJson([12], hasNext: true, nextCursor: 12));
      final (events, _) = await enter();
      final room = await connect(events);
      expect(room.membershipGrant, isNotNull);
      expect(socket.subscriptions.keys, contains(_topic));
      return events;
    }

    for (final (code, status, reason) in [
      ('AUTH_005', 403, ChatFailure.forbidden),
      ('CHAT_001', 404, ChatFailure.roomMissing),
    ]) {
      test('이전 쪽에서 $code를 받으면 방의 캐시와 실시간 구독을 지운다', () async {
        final events = await enterAcceptedRoomWithHistory();
        api.fail(_messages, status, code);

        await expectLater(repository.loadOlder('3'), _fails(reason));

        expect(await repository.membershipGrant('3'), isNull);
        expect(socket.subscriptions.keys, isNot(contains(_topic)));
        await expectLater(
          repository.watchRoom('3').first.timeout(chatTestTimeout),
          _fails(reason),
        );
        await expectLater(
          events.moveNext().timeout(chatTestTimeout),
          _fails(reason),
        );
      });
    }

    test('오프라인이면 방과 구독을 유지하고 같은 이전 쪽을 다시 받는다', () async {
      final events = await enterAcceptedRoomWithHistory();
      api.offline(_messages);

      await expectLater(repository.loadOlder('3'), _fails(ChatFailure.offline));

      expect(await repository.membershipGrant('3'), isNotNull);
      expect(socket.subscriptions.keys, contains(_topic));
      api.reply(_messages, chatPageJson([11]));
      await repository.loadOlder('3');
      expect((await next(events)).messages.map((message) => message.id), [
        '11',
        '12',
      ]);
      expect(api.requestsTo(_messages).last.queryParameters['before'], 12);
    });

    test('방을 다시 열면 이전 구독에서 늦게 온 권한 오류가 새 방을 지우지 않는다', () async {
      final oldEvents = await enterAcceptedRoomWithHistory();
      final requested = Completer<void>();
      final held = api.hold(_messages, requested: requested);
      final loading = repository.loadOlder('3');
      await requested.future.timeout(chatTestTimeout);
      final request = api.requestsTo(_messages).last;
      await oldEvents.cancel();
      final newEvents = await enterAcceptedRoomWithHistory();

      held.completeError(
        DioException.badResponse(
          statusCode: 403,
          requestOptions: request,
          response: Response(
            requestOptions: request,
            statusCode: 403,
            data: {'code': 'AUTH_005'},
          ),
        ),
      );
      await expectLater(loading, _fails(ChatFailure.forbidden));

      expect(await repository.membershipGrant('3'), isNotNull);
      socket.push(_topic, chatMessageJson(13));
      expect((await next(newEvents)).messages.last.id, '13');
    });

    test('세션 폐기 뒤 이전 쪽 응답은 세션 종료로 처리한다', () async {
      final events = await enterAcceptedRoomWithHistory();
      final requested = Completer<void>();
      final held = api.hold(_messages, requested: requested);
      final rejected = expectLater(
        repository.loadOlder('3'),
        _fails(ChatFailure.sessionEnded),
      );
      await requested.future.timeout(chatTestTimeout);

      repository.dispose();
      held.complete(chatPageJson([11]));

      await rejected;
      await expectLater(
        events.moveNext().timeout(chatTestTimeout),
        _fails(ChatFailure.sessionEnded),
      );
      expect(socket.disposed, isTrue);
    });

    test('nextCursor를 before로 보내 위쪽에 붙이고 끝나면 더 불러오지 않는다', () async {
      api
        ..reply(_detail, chatDetailJson())
        ..reply(
          _messages,
          chatPageJson([12, 11], hasNext: true, nextCursor: 11),
        )
        ..reply(_messages, chatPageJson([10, 9]));
      final (events, _) = await enter();

      await repository.loadOlder('3');
      final room = await next(events);

      expect(api.requestsTo(_messages).last.queryParameters, {
        'before': 11,
        'size': 30,
      });
      expect(room.messages.map((message) => message.id), [
        '9',
        '10',
        '11',
        '12',
      ]);
      expect(room.hasOlder, isFalse);
      await repository.loadOlder('3');
      expect(api.requestsTo(_messages), hasLength(2));
    });

    test('빈 쪽이 더 있다고 해도 끝으로 보고 같은 요청을 반복하지 않는다', () async {
      api
        ..reply(_detail, chatDetailJson())
        ..reply(
          _messages,
          chatPageJson([12, 11], hasNext: true, nextCursor: 11),
        )
        ..reply(_messages, chatPageJson([], hasNext: true, nextCursor: 11));
      final (events, _) = await enter();

      await repository.loadOlder('3');

      expect((await next(events)).hasOlder, isFalse);
      await repository.loadOlder('3');
      expect(api.requestsTo(_messages), hasLength(2));
    });

    test('불러오는 중에 다시 불러도 요청은 한 번만 나간다', () async {
      api
        ..reply(_detail, chatDetailJson())
        ..reply(
          _messages,
          chatPageJson([12, 11], hasNext: true, nextCursor: 11),
        );
      final (events, _) = await enter();
      final held = api.hold(_messages);

      final first = repository.loadOlder('3');
      final second = repository.loadOlder('3');
      held.complete(chatPageJson([10]));
      await Future.wait([first, second]);

      expect(api.requestsTo(_messages), hasLength(2));
      expect((await next(events)).messages, hasLength(3));
    });
  });

  group('대표자 변경', () {
    test('문의방 상대 대표자 재조회 중에는 차단만 보류하고 새 대표자를 확인한 뒤 다시 노출한다', () async {
      Map<String, Object?> inquiry(int userId) => {
        ...chatDetailJson(),
        'blockTarget': {
          'bandId': 3,
          'bandName': '오프비트',
          'userId': userId,
          'nickname': '대표자',
        },
      };
      api
        ..reply(_detail, inquiry(9))
        ..reply(_messages, chatPageJson([11]));
      final (events, initial) = await enter();
      expect(initial.blockTarget?.userId, 9);
      await connect(events);
      final requested = Completer<void>();
      final detail = api.hold(_detail, requested: requested);
      socket.push(_topic, {..._leaderChanged(12), 'subjectBandId': 3});
      await requested.future.timeout(chatTestTimeout);
      final pending = await next(events);
      expect(pending.blockTarget, isNull);
      expect(pending.access.canSend, isTrue);
      await expectLater(
        repository.block('3'),
        _fails(ChatFailure.notBlockable),
      );
      expect(api.requestsTo('POST /api/v1/chat-rooms/3/block'), isEmpty);

      detail.complete(inquiry(10));
      expect((await next(events)).blockTarget?.userId, 10);
    });

    test('상세 재조회 실패 뒤 일반 메시지가 와도 오류를 유지하고 재연결 성공 시 복구한다', () async {
      api
        ..reply(_detail, _concertDetail())
        ..reply(_messages, chatPageJson([11]));
      final (events, _) = await enter();
      await connect(events);
      final failure = Completer<Object>();
      final observer = repository
          .watchRoom('3')
          .listen(
            (_) {},
            onError: (Object error) {
              if (!failure.isCompleted) failure.complete(error);
            },
          );
      addTearDown(observer.cancel);
      final serverError = isA<ApiException>().having(
        (e) => e.statusCode,
        'status',
        500,
      );

      api.fail(_detail, 500, 'COMMON_999');
      socket.push(_topic, _leaderChanged(12));
      expect(await failure.future.timeout(chatTestTimeout), serverError);
      socket.push(_topic, chatMessageJson(13));
      await pumpEventQueue();
      await expectLater(
        repository.watchRoom('3').first.timeout(chatTestTimeout),
        throwsA(serverError),
      );
      await expectLater(
        repository.send('3', '권한 미확인'),
        _fails(ChatFailure.forbidden),
      );

      api.reply(_detail, _concertDetail());
      final waiting = delays.next;
      socket.drop();
      await waiting;
      final connecting = socket.nextConnect;
      delays.finish();
      await connecting;
      socket.open();
      await pumpEventQueue();

      final recovered = await repository
          .watchRoom('3')
          .first
          .timeout(chatTestTimeout);
      expect(recovered.messages.map((message) => message.id), [
        '11',
        '12',
        '13',
      ]);
      expect(recovered.access.canSend, isTrue);
      api.reply(_send, chatMessageJson(14), status: 201);
      await repository.send('3', '권한 복구');
      expect(api.requestsTo(_send), hasLength(1));
    });

    test('다른 밴드의 대표자 변경은 표시하고 상세를 갱신하되 내 발신 권한은 유지한다', () async {
      api
        ..reply(_detail, _concertDetail())
        ..reply(_messages, chatPageJson([11]));
      final (events, initial) = await enter();
      await connect(events);
      final revision = initial.access.roleRevision;
      final before = api.requestsTo(_detail).length;
      final requested = Completer<void>();
      final detail = api.hold(_detail, requested: requested);

      socket.push(_topic, {..._leaderChanged(12), 'subjectBandId': 3});
      await requested.future.timeout(chatTestTimeout);
      final pending = await next(events);
      expect(pending.messages.last.kind, ChatMessageKind.handover);
      expect(pending.messages.last.text, contains('오프비트'));
      expect(pending.access.canSend, isTrue);
      expect(pending.access.roleRevision, revision);

      detail.complete(_concertDetail());
      await pumpEventQueue();
      final refreshed = await repository
          .watchRoom('3')
          .first
          .timeout(chatTestTimeout);
      expect(api.requestsTo(_detail), hasLength(before + 1));
      expect(refreshed.access.canSend, isTrue);
      expect(refreshed.access.roleRevision, revision);
      expect(repository.roleRevision, revision);
    });

    test('중복 대표자 변경 알림은 한 번만 반영하고 최신 쓰기 권한으로 바꾼다', () async {
      api
        ..reply(_detail, _concertDetail())
        ..reply(_messages, chatPageJson([11, 10]));
      final (events, _) = await enter();
      await connect(events);
      final before = api.requestsTo(_detail).length;
      final requested = Completer<void>();
      final detail = api.hold(_detail, requested: requested);
      socket.push(_topic, _leaderChanged(12));
      await requested.future.timeout(chatTestTimeout);
      await expectLater(
        repository.send('3', '권한 확인 중'),
        _fails(ChatFailure.forbidden),
      );
      expect(api.requestsTo(_send), isEmpty);
      socket.push(_topic, _leaderChanged(12));
      detail.complete(_concertDetail(canWrite: false));

      var room = await next(events);
      while (room.access.canSend ||
          room.messages.last.kind != ChatMessageKind.handover) {
        room = await next(events);
      }
      expect(room.messages.where((m) => m.id == '12'), hasLength(1));
      expect(room.messages.last.text, contains('새리더'));
      expect(room.messages.last.text, contains('북극성'));
      expect(room.decisionAfterMessageId, isNull);
      expect(api.requestsTo(_detail), hasLength(before + 1));
    });

    test('대표자 변경이 연달아 오면 늦게 끝난 첫 상세가 전송 권한을 되살리지 않는다', () async {
      api
        ..reply(_detail, _concertDetail())
        ..reply(_messages, chatPageJson([11]));
      final (events, _) = await enter();
      await connect(events);
      final requested = Completer<void>();
      final stale = api.hold(_detail, requested: requested);
      socket.push(_topic, _leaderChanged(12));
      await requested.future.timeout(chatTestTimeout);
      api.reply(_detail, _concertDetail(canWrite: false));
      socket.push(_topic, _leaderChanged(13));
      stale.complete(_concertDetail());
      await pumpEventQueue();

      final current = await repository
          .watchRoom('3')
          .first
          .timeout(chatTestTimeout);
      expect(current.access.canSend, isFalse);
      expect(current.messages.map((message) => message.id), ['11', '12', '13']);
      await expectLater(
        repository.send('3', '권한 없음'),
        _fails(ChatFailure.forbidden),
      );
      expect(api.requestsTo(_send), isEmpty);
    });

    test('이전 방에서 늦게 끝난 대표자 재조회가 다시 연 방의 읽기 권한을 바꾸지 않는다', () async {
      api
        ..reply(_detail, chatDetailJson())
        ..reply(_messages, chatPageJson([11, 10]));
      final (previous, _) = await enter();
      await connect(previous);
      final requested = Completer<void>();
      final oldDetail = api.hold(_detail, requested: requested);
      socket.push(_topic, _leaderChanged(12));
      await requested.future.timeout(chatTestTimeout);
      await previous.cancel();

      api.reply(_detail, chatDetailJson(canWrite: false));
      final (current, room) = await enter();
      expect(room.access.canSend, isFalse);
      oldDetail.complete(chatDetailJson(canWrite: true));
      await connect(current);
      socket.push(_topic, chatMessageJson(13));
      var latest = await next(current);
      while (latest.messages.last.id != '13') {
        latest = await next(current);
      }
      expect(latest.access.canSend, isFalse);
    });
  });

  group('실시간', () {
    setUp(() {
      api
        ..reply(_detail, chatDetailJson())
        ..reply(_messages, chatPageJson([11, 10]));
    });

    test('저장된 토큰으로 연결하고 들어간 방의 topic을 구독한다', () async {
      final (events, _) = await enter();

      await connect(events);

      expect(socket.tokens, ['token-1']);
      expect(socket.subscriptions.keys, [_topic]);
    });

    test('구독으로 온 새 메시지를 뒤에 붙인다', () async {
      final (events, _) = await enter();
      await connect(events);

      socket.push(_topic, chatMessageJson(12, content: '새 메시지', bandId: 3));
      final room = await next(events);

      expect(room.messages.map((message) => message.id), ['10', '11', '12']);
      expect(room.messages.last.text, '새 메시지');
    });

    test('내가 보낸 메시지가 구독으로 한 번 더 와도 한 번만 담는다', () async {
      api.reply(_send, chatMessageJson(12, content: '안녕하세요'), status: 201);
      final (events, _) = await enter();
      await connect(events);

      await repository.send('3', '  안녕하세요  ');
      expect(api.requestsTo(_send).single.data, {'content': '안녕하세요'});
      expect((await next(events)).messages, hasLength(3));
      socket
        ..push(_topic, chatMessageJson(12, content: '안녕하세요'))
        ..push(_topic, chatMessageJson(13, bandId: 3));

      // 중복은 스냅샷을 만들지 않으므로 다음 스냅샷이 바로 13번까지 담는다.
      final room = await next(events);
      expect(room.messages.map((message) => message.id), [
        '10',
        '11',
        '12',
        '13',
      ]);
    });

    test('구독이 먼저 전한 메시지를 보내기 응답이 다시 담지 않는다', () async {
      api.reply(_send, chatMessageJson(12, content: '안녕하세요'), status: 201);
      final (events, _) = await enter();
      await connect(events);

      socket.push(_topic, chatMessageJson(12, content: '안녕하세요'));
      expect((await next(events)).messages, hasLength(3));
      await repository.send('3', '안녕하세요');

      expect((await next(events)).messages, hasLength(3));
    });

    test('다른 방의 메시지는 담지 않는다', () async {
      final (events, _) = await enter();
      await connect(events);

      socket
        ..push(_topic, chatMessageJson(50, roomId: 9))
        ..push(_topic, chatMessageJson(12));

      expect((await next(events)).messages.map((message) => message.id), [
        '10',
        '11',
        '12',
      ]);
    });

    test('다시 연결되면 REST로 끊긴 동안의 메시지를 채운다', () async {
      final (events, _) = await enter();
      await connect(events);
      api.reply(_messages, chatPageJson([13, 12, 11]));

      final waiting = delays.next;
      socket.drop();
      await waiting;
      final connecting = socket.nextConnect;
      delays.finish();
      await connecting;
      final room = await connect(events);

      expect(room.messages.map((message) => message.id), [
        '10',
        '11',
        '12',
        '13',
      ]);
      expect(socket.subscriptions.keys, [_topic]);
    });

    test('끊긴 동안 대표가 바뀌면 소켓 알림을 놓쳐도 다시 연결할 때 권한을 갱신한다', () async {
      final (events, initial) = await enter();
      expect(initial.access.canSend, isTrue);
      await connect(events);
      final before = api.requestsTo(_detail).length;
      final waiting = delays.next;
      socket.drop();
      await waiting;
      api
        ..reply(_detail, chatDetailJson(canWrite: false))
        ..reply(_messages, chatPageJson([12, 11, 10]));

      final connecting = socket.nextConnect;
      delays.finish();
      await connecting;
      var room = await connect(events);
      while (room.access.canSend || room.messages.last.id != '12') {
        room = await next(events);
      }

      expect(api.requestsTo(_detail), hasLength(before + 1));
      expect(room.messages.map((message) => message.id), ['10', '11', '12']);
      await expectLater(
        repository.send('3', '전송'),
        _fails(ChatFailure.forbidden),
      );
      expect(api.requestsTo(_send), isEmpty);
      expect(socket.subscriptions.keys, [_topic]);
    });

    test('끊긴 동안 한 쪽보다 많이 왔으면 알던 메시지와 이어질 때까지 더 받는다', () async {
      final (events, _) = await enter();
      await connect(events);
      api
        ..reply(
          _messages,
          chatPageJson([16, 15], hasNext: true, nextCursor: 15),
        )
        ..reply(
          _messages,
          chatPageJson([14, 13], hasNext: true, nextCursor: 13),
        )
        ..reply(
          _messages,
          chatPageJson([12, 11], hasNext: true, nextCursor: 11),
        );
      final before = api.requestsTo(_messages).length;

      final waiting = delays.next;
      socket.drop();
      await waiting;
      // 전송 응답으로 가장 최신 메시지를 먼저 봐도 중간 이력을 채워야 한다.
      api.reply(_send, chatMessageJson(16), status: 201);
      await repository.send('3', '안녕하세요');
      expect((await next(events)).messages.last.id, '16');
      final connecting = socket.nextConnect;
      delays.finish();
      await connecting;
      final room = await connect(events);

      expect(
        [
          for (final request in api.requestsTo(_messages).skip(before))
            request.queryParameters['before'],
        ],
        [null, 15, 13],
      );
      expect(room.messages.map((message) => message.id), [
        '10',
        '11',
        '12',
        '13',
        '14',
        '15',
        '16',
      ]);
      // 위로 더 불러올 위치는 빈 곳을 채우면서 바뀌지 않는다.
      expect(room.hasOlder, isFalse);
    });

    test('ERROR AUTH_002면 REST 호출로 토큰을 재발급받고 새 토큰으로 다시 연결한다', () async {
      final (events, _) = await enter();
      await connect(events);
      final details = api.requestsTo(_detail).length;

      final connecting = socket.nextConnect;
      // 인터셉터가 재발급해 저장소의 토큰을 바꿔 둔 상황.
      token = 'token-2';
      socket.reject('AUTH_002');

      expect(await connecting, 'token-2');
      expect(api.requestsTo(_detail), hasLength(details + 1));
      await next(events);
      await connect(events);
      expect(socket.subscriptions.keys, [_topic]);
    });

    test('재발급 중 한 방의 입장이 거절되어도 다른 방은 다시 구독한다', () async {
      const room4Topic = '/topic/chat-rooms/4';
      api
        ..reply('GET /api/v1/chat-rooms/4', {
          ...chatDetailJson(),
          'chatRoomId': 4,
        })
        ..reply('GET /api/v1/chat-rooms/4/messages', chatPageJson([]));
      final (room3, _) = await enter();
      await connect(room3);
      final room4 = StreamIterator(repository.watchRoom('4'));
      addTearDown(room4.cancel);
      await next(room4);
      expect(socket.subscriptions.keys, containsAll([_topic, room4Topic]));
      // 권한 오류를 표시하는 화면이 계속 열려 있는 경우를 재현한다.
      final keepingRoom = repository
          .watchRoom('3')
          .listen((_) {}, onError: (Object _) {});
      addTearDown(keepingRoom.cancel);
      final detailRequested = Completer<void>();
      final oldDetail = api.hold(_detail, requested: detailRequested);
      api.fail('POST /api/v1/chat-rooms/3/accept', 409, 'CHAT_003');
      await expectLater(
        repository.decideInquiry('3', InquiryDecision.accepted),
        _fails(ChatFailure.decisionConflict),
      );
      await detailRequested.future.timeout(chatTestTimeout);
      api.fail(_detail, 403, 'AUTH_005');
      token = 'token-2';
      final connecting = socket.nextConnect;
      socket.reject('AUTH_002');

      expect(await connecting, 'token-2');
      socket.open();
      expect(socket.subscriptions.keys, [room4Topic]);
      oldDetail.complete(chatDetailJson());
      await pumpEventQueue();
      expect(socket.subscriptions.keys, [room4Topic]);
      await expectLater(
        repository.watchRoom('3').first.timeout(chatTestTimeout),
        _fails(ChatFailure.forbidden),
      );
      socket.push(room4Topic, chatMessageJson(12, roomId: 4));
      var updated = await next(room4);
      while (updated.messages.isEmpty) {
        updated = await next(room4);
      }
      expect(updated.messages.single.id, '12');
    });

    for (final code in ['AUTH_001', 'AUTH_003']) {
      test('ERROR $code면 SessionExpiry로 로그아웃을 알린다', () async {
        final (events, _) = await enter();
        await connect(events);
        final notified = expiry.stream.first.timeout(chatTestTimeout);

        socket.reject(code);

        expect(await notified, code);
        expect(socket.tokens, hasLength(1));
      });
    }

    test('읽을 수 없는 프레임이 오면 REST로 다시 받는다', () async {
      final (events, _) = await enter();
      await connect(events);
      api.reply(_messages, chatPageJson([12, 11, 10]));

      socket.subscriptions[_topic]!('not json');

      expect((await next(events)).messages, hasLength(3));
    });

    test('방에서 나가면 구독을 해제하고 연결을 닫는다', () async {
      final (events, _) = await enter();
      await connect(events);

      await events.cancel();

      expect(socket.log, [
        'subscribe $_topic',
        'unsubscribe $_topic',
        'disconnect',
      ]);
    });
  });

  group('보내기', () {
    setUp(() {
      api
        ..reply(_detail, chatDetailJson())
        ..reply(_messages, chatPageJson([]));
    });

    test('첫 전송이 끝나기 전에 같은 문의방에 다시 들어오면 새 구독에서 저장된 메시지를 조회한다', () async {
      api.reply(_inquiry, {'chatRoomId': 3, 'created': true}, status: 201);
      final id = await repository.createInquiry(
        recruitPostId: '11',
        bandId: '2',
      );
      final (old, _) = await enter();
      final requested = Completer<void>();
      final response = api.hold(_send, requested: requested);
      final sending = repository.send(id, '첫 문의');
      await requested.future.timeout(chatTestTimeout);
      await old.cancel();
      final (current, empty) = await enter();
      expect(empty.messages, isEmpty);

      final message = chatMessageJson(10, content: '첫 문의');
      api.reply(_messages, {
        ...chatPageJson([]),
        'messages': [message],
      });
      response.complete(message);
      await sending;
      expect((await next(current)).messages.single.text, message['content']);
      expect(api.requestsTo(_send), hasLength(1));
      expect((await connect(current)).messages.single.id, '10');
    });

    for (final (reason, response) in [
      ('다른 방', chatMessageJson(12, roomId: 4)),
      ('빈 본문', chatMessageJson(12, content: ' ')),
      ('잘못된 번호', chatMessageJson(0)),
      ('시스템 알림', chatMessageJson(12, systemType: 'ACCEPTED')),
    ]) {
      test('전송 응답에 $reason 오류가 있으면 성공 처리하거나 말풍선으로 표시하지 않는다', () async {
        api.reply(_send, response);
        final (events, _) = await enter();
        await expectLater(repository.send('3', '문의'), throwsFormatException);
        expect((await connect(events)).messages, isEmpty);
      });
    }

    test('빈 메시지와 1000자 초과는 요청 없이 막는다', () async {
      await expectLater(
        repository.send('3', '   '),
        _fails(ChatFailure.emptyMessage),
      );
      await expectLater(
        repository.send('3', 'a' * 1001),
        _fails(ChatFailure.messageTooLong),
      );
      expect(api.requests, isEmpty);
    });

    test('1000자는 보낸다', () async {
      api.reply(_send, chatMessageJson(12), status: 201);

      await repository.send('3', 'a' * 1000);

      expect(api.requestsTo(_send), hasLength(1));
    });

    for (final (code, status, reason) in [
      ('CHAT_001', 404, ChatFailure.roomMissing),
      ('AUTH_005', 403, ChatFailure.forbidden),
      ('CHAT_014', 409, ChatFailure.counterpartLeft),
      ('COMMON_004', 400, ChatFailure.invalidInput),
      ('MODERATION_001', 400, ChatFailure.forbiddenWord),
      ('AUTH_001', 401, ChatFailure.sessionEnded),
      ('AUTH_003', 401, ChatFailure.sessionEnded),
    ]) {
      test('보내기 오류 $code는 $reason 상태가 된다', () async {
        api.fail(_send, status, code);

        await expectLater(repository.send('3', '안녕하세요'), _fails(reason));
      });
    }

    test('서버에 닿지 못하면 오프라인 상태가 된다', () async {
      api.offline(_send);

      await expectLater(
        repository.send('3', '안녕하세요'),
        _fails(ChatFailure.offline),
      );
    });

    test('전송이 거절돼도 팀원으로 읽을 수 있으면 상세를 갱신하고 구독을 유지한다', () async {
      final (events, _) = await enter();
      await connect(events);
      api
        ..fail(_send, 403, 'AUTH_005')
        ..reply(_detail, chatDetailJson(canWrite: false));

      await expectLater(
        repository.send('3', '메시지'),
        _fails(ChatFailure.forbidden),
      );
      var room = await next(events);
      while (room.access.canSend) {
        room = await next(events);
      }
      expect(socket.subscriptions.keys, contains(_topic));
    });

    test('상대가 나간 방(CHAT_014)은 상세를 다시 받아 입력을 막는다', () async {
      final (events, first) = await enter();
      expect(first.counterpartLeft, isFalse);
      api
        ..fail(_send, 409, 'CHAT_014')
        ..reply(_detail, {
          ...chatDetailJson(canWrite: false),
          'counterpartLeft': true,
        });

      await expectLater(
        repository.send('3', '메시지'),
        _fails(ChatFailure.counterpartLeft),
      );
      var room = await next(events);
      while (!room.counterpartLeft) {
        room = await next(events);
      }
      expect(room.access.canSend, isFalse);
      expect(api.requestsTo(_send), hasLength(1));
    });

    test('공연 채팅방은 counterpartLeft 값이 와도 상대가 나간 방으로 보지 않는다', () async {
      api
        ..reply(_detail, {..._concertDetail(), 'counterpartLeft': true})
        ..reply(_messages, chatPageJson([]));
      final (_, room) = await enter();
      expect(room.counterpartLeft, isFalse);
    });

    test('표에 없는 서버 오류는 원래 오류를 그대로 던진다', () async {
      api.fail(_send, 500, 'COMMON_999');

      await expectLater(
        repository.send('3', '안녕하세요'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.code,
            'code',
            'COMMON_999',
          ),
        ),
      );
    });
  });

  group('문의하기', () {
    for (final status in [201, 200]) {
      test('$status 응답 모두 이동할 방 id를 돌려준다', () async {
        api.reply(_inquiry, {
          'chatRoomId': 3,
          'created': status == 201,
        }, status: status);

        final roomId = await repository.createInquiry(
          recruitPostId: '11',
          bandId: '2',
        );

        expect(roomId, '3');
        expect(api.requests.single.data, {'recruitPostId': 11, 'bandId': 2});
      });
    }

    test('CHAT_006이면 한 번 더 요청해 기존 방을 받는다', () async {
      api
        ..fail(_inquiry, 409, 'CHAT_006')
        ..reply(_inquiry, {'chatRoomId': 3, 'created': false});

      expect(
        await repository.createInquiry(recruitPostId: '11', bandId: '2'),
        '3',
      );
      expect(api.requests, hasLength(2));
    });

    for (final (code, status, reason) in [
      ('AUTH_005', 403, ChatFailure.forbidden),
      ('RECRUIT_001', 404, ChatFailure.postMissing),
      ('CHAT_002', 400, ChatFailure.ownPost),
      ('CHAT_004', 400, ChatFailure.postClosed),
      ('CHAT_006', 409, ChatFailure.inquiryBusy),
    ]) {
      test('문의하기 오류 $code는 $reason 상태가 된다', () async {
        api.fail(_inquiry, status, code);

        await expectLater(
          repository.createInquiry(recruitPostId: '11', bandId: '2'),
          _fails(reason),
        );
      });
    }

    test('만든 뒤 메시지함을 다시 조회한다', () async {
      api
        ..reply(_inbox, _inboxJson([]))
        ..reply(_inbox, _inboxJson([_summaryJson(3, direction: 'SENT')]))
        ..reply(_inquiry, {'chatRoomId': 3, 'created': true}, status: 201);
      final inbox = StreamIterator(repository.inbox());
      addTearDown(inbox.cancel);
      expect(await next(inbox), isEmpty);

      await repository.createInquiry(recruitPostId: '11', bandId: '2');

      expect((await next(inbox)).single.id, '3');
    });
  });

  group('수락·거절', () {
    for (final (decision, path, kind) in [
      (InquiryDecision.accepted, 'accept', ChatMessageKind.invitation),
      (InquiryDecision.rejected, 'reject', ChatMessageKind.rejection),
    ]) {
      test('$path 응답의 시스템 메시지로 결정과 버튼 권한을 바꾼다', () async {
        api
          ..reply(_detail, chatDetailJson(myBandIds: [3], canAnswer: true))
          ..reply(_messages, chatPageJson([10]))
          ..reply(
            'POST /api/v1/chat-rooms/3/$path',
            chatMessageJson(
              11,
              systemType: decision == InquiryDecision.accepted
                  ? 'ACCEPTED'
                  : 'REJECTED',
              bandId: 3,
            ),
          );
        final (events, entered) = await enter();
        expect(entered.access.canDecide, isTrue);

        final decided = await repository.decideInquiry('3', decision);

        expect(decided.decision, decision);
        expect(decided.access.canDecide, isFalse);
        expect(decided.messages.last.kind, kind);
        expect(decided.decisionAfterMessageId, '11');
        expect(
          decided.membershipGrant == null,
          decision != InquiryDecision.accepted,
        );
        expect((await next(events)).decision, decision);
      });
    }

    test('구독으로 온 수락 시스템 메시지는 결정과 버튼 권한을 바꾼다', () async {
      api
        ..reply(_detail, chatDetailJson(myBandIds: [3], canAnswer: true))
        ..reply(_messages, chatPageJson([10]));
      final (events, entered) = await enter();
      expect(entered.access.canDecide, isTrue);
      await connect(events);

      socket.push(
        _topic,
        chatMessageJson(12, systemType: 'ACCEPTED', bandId: 3),
      );
      final room = await next(events);

      expect(room.decision, InquiryDecision.accepted);
      expect(room.access.canDecide, isFalse);
      expect(room.decisionAfterMessageId, '12');
    });

    for (final (code, status, reason) in [
      ('CHAT_001', 404, ChatFailure.roomMissing),
      ('AUTH_005', 403, ChatFailure.forbidden),
      ('CONCERT_001', 404, ChatFailure.concertMissing),
    ]) {
      test('수락 오류 $code는 $reason 상태가 된다', () async {
        api
          ..reply(_detail, chatDetailJson(myBandIds: [3], canAnswer: true))
          ..reply(_messages, chatPageJson([]))
          ..fail('POST /api/v1/chat-rooms/3/accept', status, code);
        await enter();

        await expectLater(
          repository.decideInquiry('3', InquiryDecision.accepted),
          _fails(reason),
        );
      });
    }

    test('CHAT_003이면 이미 처리됐다고 알리고 지금 결과를 다시 받는다', () async {
      api
        ..reply(_detail, chatDetailJson(myBandIds: [3], canAnswer: true))
        ..reply(_detail, chatDetailJson(status: 'REJECTED', myBandIds: [3]))
        ..reply(_messages, chatPageJson([]))
        ..fail('POST /api/v1/chat-rooms/3/accept', 409, 'CHAT_003');
      final (events, _) = await enter();

      await expectLater(
        repository.decideInquiry('3', InquiryDecision.accepted),
        _fails(ChatFailure.decisionConflict),
      );

      // 방 상세와 메시지를 함께 다시 받는다. 상세가 반영된 스냅샷까지 기다린다.
      var room = await next(events);
      while (room.decision != InquiryDecision.rejected) {
        room = await next(events);
      }
      expect(room.access.canDecide, isFalse);
    });

    test('열려 있지 않은 방은 요청 없이 막는다', () async {
      await expectLater(
        repository.decideInquiry('3', InquiryDecision.accepted),
        _fails(ChatFailure.roomMissing),
      );
      expect(api.requests, isEmpty);
    });
  });

  group('읽음 처리', () {
    /// 서버가 방 3의 읽음 위치(cursor)와 최근 쪽을 준 상태로 들어간다.
    Future<StreamIterator<ChatRoom>> enterWithCursor(
      int? cursor,
      Map<String, Object?> page,
    ) async {
      api
        ..reply(_detail, {...chatDetailJson(), 'myLastReadMessageId': cursor})
        ..reply(_messages, page);
      final (events, _) = await enter();
      return events;
    }

    Future<void> settle() => pumpEventQueue(times: 200);

    List<Object?> sentReads() => [
      for (final request in api.requestsTo(_read))
        (request.data as Map<String, Object?>)['lastReadMessageId'],
    ];

    void see(Iterable<String> ids) {
      for (final id in ids) {
        repository.markRead('3', id);
      }
    }

    test('공연방은 최신 쪽을 받아도 읽지 않고 화면에 실제 보인 마지막 메시지까지 읽는다', () async {
      api
        ..reply(_detail, {..._concertDetail(), 'myLastReadMessageId': null})
        ..reply(
          _messages,
          chatPageJson(
            List.generate(30, (i) => 60 - i),
            hasNext: true,
            nextCursor: 31,
          ),
        )
        ..reply(_read, null);
      final (_, room) = await enter();
      await settle();
      expect(room.hasOlder, isTrue);
      expect(sentReads(), isEmpty);

      see(['55', '60']);
      await settle();
      expect(sentReads(), [60]);
      expect(api.requestsTo(_messages), hasLength(1));
      see(['55']);
      await settle();
      expect(sentReads(), [60]);
    });

    test('안 본 메시지가 사이에 있으면 올리지 않고 이어서 본 만큼만 누적해 올린다', () async {
      api.reply(_read, null);
      await enterWithCursor(9, chatPageJson([12, 11, 10]));

      see(['12']);
      await settle();
      expect(api.requestsTo(_read), isEmpty);

      see(['10']);
      await settle();
      expect(sentReads(), [10]);

      see(['11']);
      await settle();
      expect(sentReads(), [10, 12]);

      see(['12', '12', '10', '11']);
      await settle();
      expect(sentReads(), [10, 12]);
    });

    test('메시지 id가 비어 있어도 가진 메시지를 모두 봐야 올린다', () async {
      api.reply(_read, null);
      await enterWithCursor(9, chatPageJson([14, 12, 10]));

      see(['10', '14']);
      await settle();
      expect(sentReads(), [10]);

      see(['12']);
      await settle();
      expect(sentReads(), [10, 14]);
    });

    test('최근 쪽만 받아 읽음 위치와 이어지지 않으면 이전 쪽을 받기 전까지 올리지 않는다', () async {
      api.reply(_read, null);
      final events = await enterWithCursor(
        9,
        chatPageJson([12, 11, 10], hasNext: true, nextCursor: 10),
      );

      see(['12', '11', '10']);
      await settle();
      expect(api.requestsTo(_read), isEmpty);

      api.reply(_messages, chatPageJson([9]));
      await repository.loadOlder('3');
      await next(events);
      see(['12']);
      await settle();
      expect(sentReads(), [12]);
    });

    test('읽음 위치가 없으면 처음부터 모두 받아 모두 봤을 때만 올린다', () async {
      api.reply(_read, null);
      final events = await enterWithCursor(
        null,
        chatPageJson([12, 11], hasNext: true, nextCursor: 11),
      );

      see(['12', '11']);
      await settle();
      expect(api.requestsTo(_read), isEmpty);

      api.reply(_messages, chatPageJson([10]));
      await repository.loadOlder('3');
      await next(events);
      see(['12']);
      await settle();
      expect(api.requestsTo(_read), isEmpty);

      see(['10']);
      await settle();
      expect(sentReads(), [12]);
    });

    test('보내는 중에 본 메시지는 한 요청으로 합쳐 끝난 뒤 한 번만 올린다', () async {
      await enterWithCursor(9, chatPageJson([12, 11, 10]));
      final requested = Completer<void>();
      final held = api.hold(_read, requested: requested);
      api.reply(_read, null);

      see(['10']);
      await requested.future.timeout(chatTestTimeout);
      see(['11', '12', '11']);
      await settle();
      expect(sentReads(), [10]);

      held.complete(null);
      await settle();

      expect(sentReads(), [10, 12]);
    });

    test('성공 뒤 다시 받은 메시지함은 가짜 0이 아니라 서버 안 읽은 수를 보여 준다', () async {
      api
        ..reply(_read, null)
        ..reply(
          _inbox,
          _inboxJson([
            {..._summaryJson(3), 'unreadCount': 5},
          ]),
        )
        ..reply(
          _inbox,
          _inboxJson([
            {..._summaryJson(3), 'unreadCount': 2},
          ]),
        );
      final inbox = StreamIterator(repository.inbox());
      addTearDown(inbox.cancel);
      expect((await next(inbox)).single.unreadCount, 5);
      await enterWithCursor(9, chatPageJson([12, 11, 10]));

      see(['10', '11', '12']);
      var count = (await next(inbox)).single.unreadCount;
      while (count != 2) {
        count = (await next(inbox)).single.unreadCount;
      }

      expect(count, 2);
    });

    test('공연방을 닫을 때 앞선 읽음 응답이 늦어도 닫기 전 본 최신 위치를 보낸다', () async {
      final requested = Completer<void>();
      api
        ..reply(_detail, {..._concertDetail(), 'myLastReadMessageId': 9})
        ..reply(_messages, chatPageJson([12, 11, 10]));
      final held = api.hold(_read, requested: requested);
      api.reply(_read, null);
      final (room, _) = await enter();
      see(['10']);
      await requested.future.timeout(chatTestTimeout);
      see(['11', '12']);
      await room.cancel();
      held.complete(null);
      await settle();
      expect(sentReads(), [10, 12]);
    });

    test('방을 나갔거나 폐기된 뒤 끝난 응답은 새 읽음 요청을 만들지 않는다', () async {
      final events = await enterWithCursor(9, chatPageJson([12, 11, 10]));
      final requested = Completer<void>();
      final held = api.hold(_read, requested: requested);
      api.reply(_read, null);
      see(['10']);
      await requested.future.timeout(chatTestTimeout);
      see(['12', '11']);

      await events.cancel();
      held.complete(null);
      await settle();
      see(['10', '11', '12']);
      await settle();
      expect(sentReads(), [10]);
    });

    test('폐기 뒤에 끝난 읽음 응답은 쌓인 관찰을 보내지 않는다', () async {
      await enterWithCursor(9, chatPageJson([12, 11, 10]));
      final requested = Completer<void>();
      final held = api.hold(_read, requested: requested);
      api.reply(_read, null);
      see(['10']);
      await requested.future.timeout(chatTestTimeout);
      see(['11', '12']);

      repository.dispose();
      held.complete(null);
      await settle();

      expect(sentReads(), [10]);
    });

    for (final (code, status) in [
      ('AUTH_005', 403),
      ('CHAT_001', 404),
      ('CHAT_007', 409),
    ]) {
      test('읽음 오류 $code는 같은 관찰이 반복돼도 다시 보내지 않는다', () async {
        api.fail(_read, status, code);
        await enterWithCursor(9, chatPageJson([12, 11, 10]));

        see(['10']);
        await settle();
        see(['10', '10', '10']);
        await settle();

        expect(sentReads(), [10]);
      });
    }

    test('일시 오류는 같은 관찰로 반복 재시도하지 않고 다음 새 관찰에서 다시 보낸다', () async {
      api.offline(_read);
      await enterWithCursor(9, chatPageJson([12, 11, 10]));

      see(['10']);
      await settle();
      see(['10', '10']);
      await settle();
      expect(sentReads(), [10]);

      api.reply(_read, null);
      see(['11']);
      await settle();

      expect(sentReads(), [10, 11]);
    });
  });

  group('세션 종료', () {
    test('일시정지한 방의 대기 데이터는 폐기 뒤 재개해도 전달하지 않는다', () async {
      api
        ..reply(_detail, chatDetailJson())
        ..reply(_messages, chatPageJson([10]))
        ..reply(_send, chatMessageJson(11), status: 201);
      final events = StreamIterator(repository.watchRoom('3'));
      addTearDown(events.cancel);
      expect((await next(events)).messages.single.id, '10');

      await repository.send('3', '안녕하세요');
      repository.dispose();

      await expectLater(events.moveNext(), _fails(ChatFailure.sessionEnded));
    });

    test('폐기하면 구독을 세션 종료로 끝내고 소켓을 닫는다', () async {
      api
        ..reply(_detail, chatDetailJson())
        ..reply(_messages, chatPageJson([]))
        ..reply(_inbox, _inboxJson([]));
      final (room, _) = await enter();
      final inbox = StreamIterator(repository.inbox());
      addTearDown(inbox.cancel);
      await next(inbox);

      repository.dispose();

      await expectLater(room.moveNext(), _fails(ChatFailure.sessionEnded));
      await expectLater(inbox.moveNext(), _fails(ChatFailure.sessionEnded));
      expect(socket.disposed, isTrue);
    });

    test('폐기된 핸들은 읽기·쓰기·구독을 모두 거부한다', () async {
      repository.dispose();

      expect(() => repository.roleRevision, _fails(ChatFailure.sessionEnded));
      expect(
        () => repository.markRead('3', '1'),
        _fails(ChatFailure.sessionEnded),
      );
      await expectLater(
        repository.send('3', '안녕하세요'),
        _fails(ChatFailure.sessionEnded),
      );
      await expectLater(
        repository.createInquiry(recruitPostId: '11', bandId: '2'),
        _fails(ChatFailure.sessionEnded),
      );
      await expectLater(
        repository.decideInquiry('3', InquiryDecision.accepted),
        _fails(ChatFailure.sessionEnded),
      );
      await expectLater(
        repository.watchRoom('3').first,
        _fails(ChatFailure.sessionEnded),
      );
      await expectLater(
        repository.inbox().first,
        _fails(ChatFailure.sessionEnded),
      );
      expect(api.requests, isEmpty);
    });

    test('폐기 뒤에 도착한 이전 세션의 응답은 버린다', () async {
      final held = api.hold(_send);
      final sending = repository.send('3', '안녕하세요');
      final rejected = expectLater(sending, _fails(ChatFailure.sessionEnded));

      repository.dispose();
      held.complete(chatMessageJson(12));

      await rejected;
    });
  });

  group('신고·차단', () {
    const report = 'POST /api/v1/chat-rooms/3/reports';
    const block = 'POST /api/v1/chat-rooms/3/block';

    for (final length in [100, 101]) {
      test('기타 신고 한글 $length 자 경계를 요청 전에 검사한다', () async {
        final detail = '가' * length;
        api.reply(report, {'reportId': 1}, status: 201);

        if (length == 100) {
          await repository.report(
            '3',
            ChatReportReason.etc,
            detail: ' $detail ',
          );
          expect(api.requestsTo(report).single.data, {
            'reason': 'ETC',
            'detail': detail,
          });
        } else {
          await expectLater(
            repository.report('3', ChatReportReason.etc, detail: detail),
            _fails(ChatFailure.invalidInput),
          );
          expect(api.requestsTo(report), isEmpty);
        }
      });
    }

    test('신고는 서버 사유 값을 보내고 기타일 때만 다듬은 내용을 보낸다', () async {
      api
        ..reply(report, {'reportId': 1}, status: 201)
        ..reply(report, {'reportId': 2}, status: 201);

      await repository.report(
        '3',
        ChatReportReason.abuseHarassment,
        detail: '보내지 않는 내용',
      );
      await repository.report('3', ChatReportReason.etc, detail: '  계좌 요구  ');

      expect(
        [for (final request in api.requestsTo(report)) request.data],
        [
          {'reason': 'ABUSE_HARASSMENT'},
          {'reason': 'ETC', 'detail': '계좌 요구'},
        ],
      );
    });

    test('기타 내용이 비면 요청 없이 막고, 서버의 REPORT_001도 같은 상태다', () async {
      await expectLater(
        repository.report('3', ChatReportReason.etc, detail: '   '),
        _fails(ChatFailure.reportDetailRequired),
      );
      expect(api.requests, isEmpty);

      api.fail(report, 400, 'REPORT_001');
      await expectLater(
        repository.report('3', ChatReportReason.etc, detail: '내용'),
        _fails(ChatFailure.reportDetailRequired),
      );
    });

    test('차단에 성공하면 메시지함을 다시 조회한다', () async {
      api
        ..reply(_inbox, _inboxJson([_summaryJson(3)]))
        ..reply(block, null)
        ..reply(_inbox, _inboxJson([]));
      final events = StreamIterator(repository.inbox());
      addTearDown(events.cancel);
      expect((await next(events)).single.id, '3');

      await repository.block('3');

      expect(await next(events), isEmpty);
      expect(api.requestsTo(block).single.data, isNull);
    });

    for (final (code, reason) in [
      ('CHAT_010', ChatFailure.notBlockable),
      ('CHAT_011', ChatFailure.notBlockable),
      ('CHAT_012', ChatFailure.blockedByMe),
      ('CHAT_013', ChatFailure.blockedByCounterpart),
    ]) {
      test('차단 오류 $code는 $reason 상태가 된다', () async {
        api.fail(block, 400, code);

        await expectLater(repository.block('3'), _fails(reason));
      });
    }

    test('방 상세의 차단 대상을 문의방 스냅샷에 담는다', () async {
      api
        ..reply(_detail, {
          ...chatDetailJson(),
          'blockTarget': {
            'bandId': 3,
            'bandName': '오프비트',
            'userId': 9,
            'nickname': '김민수',
          },
        })
        ..reply(_messages, chatPageJson([]));

      final (_, room) = await enter();

      expect(room.blockTarget?.bandName, '오프비트');
      expect(room.blockTarget?.nickname, '김민수');
      expect(room.blockTarget?.userId, 9);
      expect(room.blockTarget?.bandId, 3);
    });

    for (final (userId, bandId) in [
      (null, 3),
      (9, null),
      (0, 3),
      (9, -1),
      (9.5, 3),
      (9, '3'),
    ]) {
      test('차단 대상 ID $userId/$bandId 가 불명확하면 대상 자체를 제공하지 않는다', () async {
        api
          ..reply(_detail, {
            ...chatDetailJson(),
            'blockTarget': {
              'userId': userId,
              'bandId': bandId,
              'bandName': '테스트 밴드',
              'nickname': '테스트 대표자',
            },
          })
          ..reply(_messages, chatPageJson([]));
        final (_, room) = await enter();
        expect(room.blockTarget, isNull);
      });
    }

    test('차단 대상이 없으면 차단할 수 없는 방이다', () async {
      api
        ..reply(_detail, chatDetailJson())
        ..reply(_messages, chatPageJson([]));

      final (_, room) = await enter();

      expect(room.blockTarget, isNull);
    });
  });

  group('방 알림 설정', () {
    const notification = 'PATCH /api/v1/chat-rooms/3/notification';

    test('방 상세에 알림 설정이 없으면 켜진 방으로 본다', () async {
      api
        ..reply(_detail, chatDetailJson())
        ..reply(_messages, chatPageJson([]));

      final (_, room) = await enter();

      expect(room.muted, isFalse);
    });

    test('알림 설정을 서버에 저장하고 열린 방과 메시지함에 반영한다', () async {
      api
        ..reply(
          _inbox,
          _inboxJson([
            {..._summaryJson(3), 'muted': true},
          ]),
        )
        ..reply(_detail, {...chatDetailJson(), 'muted': true})
        ..reply(_messages, chatPageJson([]))
        ..reply(notification, null)
        ..reply(
          _inbox,
          _inboxJson([
            {..._summaryJson(3), 'muted': false},
          ]),
        );
      final inbox = StreamIterator(repository.inbox());
      addTearDown(inbox.cancel);
      expect((await next(inbox)).single.muted, isTrue);
      final (events, room) = await enter();
      expect(room.muted, isTrue);

      await repository.setMuted('3', false);

      expect(api.requestsTo(notification).single.data, {'muted': false});
      expect((await next(events)).muted, isFalse);
      expect((await next(inbox)).single.muted, isFalse);
    });
  });
}
