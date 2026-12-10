import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/core/network/api_log_interceptor.dart';
import 'package:highfive/core/network/auth_interceptor.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/core/storage/secure_store.dart';
import 'package:highfive/features/chat/data/services/chat_service.dart';

import '../chat_api_stub.dart';

void main() {
  late ChatApiStub api;
  late ChatService service;

  setUp(() {
    api = ChatApiStub();
    service = ChatService(chatTestDio(api));
  });

  test('dispose는 같은 서비스의 진행·후속 호출을 취소하고 새 서비스는 유지한다', () async {
    final started = Completer<void>();
    final release = Completer<void>();
    var count = 0;
    final dio = chatTestDio(api)
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) async {
            if (++count == 2) started.complete();
            await release.future;
            handler.next(options);
          },
        ),
      );
    service = ChatService(dio);
    final cancelled = isA<UnknownApiException>().having(
      (error) => error.cause,
      'cause',
      DioExceptionType.cancel,
    );
    final first = expectLater(service.fetchRoom(3), throwsA(cancelled));
    final second = expectLater(
      service.sendMessage(3, content: 'private-message'),
      throwsA(cancelled),
    );
    await started.future.timeout(chatTestTimeout);

    service.dispose();
    service.dispose();
    release.complete();
    await Future.wait([first, second]);
    await expectLater(service.accept(3), throwsA(cancelled));
    expect(api.requests, isEmpty);

    api.reply('GET /api/v1/chat-rooms/3', chatDetailJson());
    final activeService = ChatService(dio);
    final detail = await activeService.fetchRoom(3);
    expect(detail.chatRoomId, 3);
    expect(api.requests, hasLength(1));
  });

  for (final retryStatus in [200, 400]) {
    test('채팅 본문은 인증 재발급 후 plain Dio의 $retryStatus 로그에도 노출되지 않는다', () async {
      FlutterSecureStorage.setMockInitialValues({
        SecureStore.accessTokenKey: 'old-access',
        SecureStore.refreshTokenKey: 'old-refresh',
      });
      final logs = <String>[];
      const route = 'POST /api/v1/chat-rooms/3/messages';
      api
        ..fail(route, 401, 'AUTH_002')
        ..reply('POST ${AuthInterceptor.refreshPath}', {
          'accessToken': 'new-access',
          'refreshToken': 'new-refresh',
        })
        ..reply(
          route,
          chatMessageJson(13, content: 'private-response'),
          status: retryStatus,
        );
      final plainDio = chatTestDio(api)
        ..interceptors.add(ApiLogInterceptor(log: logs.add));
      final dio = chatTestDio(api)
        ..interceptors.add(ApiLogInterceptor(log: logs.add))
        ..interceptors.add(
          AuthInterceptor(
            store: SecureStore(const FlutterSecureStorage()),
            plainDio: plainDio,
            expiry: SessionExpiry(),
          ),
        );
      service = ChatService(dio);

      final request = service.sendMessage(3, content: 'private-request');
      if (retryStatus == 200) {
        expect((await request).content, 'private-response');
      } else {
        await expectLater(request, throwsA(isA<ApiException>()));
      }

      expect(api.requestsTo(route), hasLength(2));
      final all = logs.join('\n');
      expect(all, contains('/api/v1/chat-rooms/3/messages'));
      expect(all, contains('$retryStatus'));
      expect(all, isNot(contains('private-request')));
      expect(all, isNot(contains('private-response')));
      expect(all, isNot(contains('senderNickname')));
    });
  }

  for (final status in [201, 200]) {
    test('문의하기는 공고와 밴드를 보내고 $status 응답의 방 id를 읽는다', () async {
      api.reply('POST /api/v1/chat-rooms/inquiries', {
        'chatRoomId': 3,
        'created': status == 201,
      }, status: status);

      final created = await service.createInquiry(recruitPostId: 11, bandId: 2);

      final request = api.requests.single;
      expect(request.data, {'recruitPostId': 11, 'bandId': 2});
      expect(created.chatRoomId, 3);
    });
  }

  test('메시지함은 page·size로 조회하고 항목과 다음 쪽 여부를 읽는다', () async {
    api.reply('GET /api/v1/chat-rooms', {
      'content': [
        {
          'chatRoomId': 3,
          'type': 'INQUIRY',
          'direction': 'RECEIVED',
          'inquiryStatus': 'PENDING',
          'concertId': 7,
          'concertTitle': 'Loud Sunday',
          'counterpartBand': {'bandId': 2, 'name': '소음공장'},
          'lastMessage': {
            'messageId': 12,
            'type': 'TEXT',
            'systemType': null,
            'content': '안녕하세요',
            'createdAt': '2026-11-29T14:00:00',
          },
          'lastActivityAt': '2026-11-29T14:00:00',
        },
        {
          'chatRoomId': 4,
          'type': 'INQUIRY',
          'direction': 'SENT',
          'inquiryStatus': 'ACCEPTED',
          'concertId': 8,
          'concertTitle': '다른 공연',
          'counterpartBand': {'bandId': 5, 'name': '상대'},
          'lastMessage': null,
          'lastActivityAt': '2026-11-28T09:30:00',
        },
      ],
      'page': 2,
      'size': 20,
      'totalElements': 22,
      'totalPages': 2,
      'hasNext': false,
    });

    final page = await service.fetchRooms(page: 2, size: 20);

    expect(api.requests.single.queryParameters, {
      'page': 2,
      'size': 20,
      'tab': 'ALL',
    });
    expect(page.hasNext, isFalse);
    expect(page.content.first.chatRoomId, 3);
    expect(page.content.first.direction, 'RECEIVED');
    expect(page.content.first.counterpartBand?.name, '소음공장');
    expect(page.content.first.lastMessage!.content, '안녕하세요');
    expect(page.content.first.lastActivityAt, DateTime(2026, 11, 29, 14));
    expect(page.content.last.inquiryStatus, 'ACCEPTED');
    expect(page.content.last.lastMessage, isNull);
  });

  test('방 상세는 양쪽 밴드·내 밴드·쓰기와 답변 권한을 읽는다', () async {
    api.reply(
      'GET /api/v1/chat-rooms/3',
      chatDetailJson(myBandIds: [3], canWrite: false, canAnswer: true),
    );

    final detail = await service.fetchRoom(3);

    expect(detail.chatRoomId, 3);
    expect(detail.inquiryStatus, 'PENDING');
    expect(detail.recruitPostId, 11);
    expect(detail.concertId, 7);
    expect(detail.targetBand?.bandId, 3);
    expect(detail.inquirerBand?.name, '소음공장');
    expect(detail.myBandIds, [3]);
    expect(detail.canWrite, isFalse);
    expect(detail.canAnswer, isTrue);
  });

  test('메시지 조회는 처음에는 size만, 이어서는 before 커서를 보낸다', () async {
    api
      ..reply(
        'GET /api/v1/chat-rooms/3/messages',
        chatPageJson([12, 11], hasNext: true, nextCursor: 11),
      )
      ..reply('GET /api/v1/chat-rooms/3/messages', chatPageJson([10]));

    final first = await service.fetchMessages(3, size: 30);
    final older = await service.fetchMessages(3, before: 11, size: 30);

    expect(api.requests.first.queryParameters, {'size': 30});
    expect(api.requests.last.queryParameters, {'before': 11, 'size': 30});
    expect(first.messages.map((message) => message.messageId), [12, 11]);
    expect(first.hasNext, isTrue);
    expect(first.nextCursor, 11);
    expect(first.messages.first.senderBandId, 2);
    expect(first.messages.first.createdAt, DateTime(2026, 11, 29, 14));
    expect(older.hasNext, isFalse);
    expect(older.nextCursor, isNull);
  });

  test('메시지 보내기는 content만 보내고 저장된 메시지를 읽는다', () async {
    api.reply(
      'POST /api/v1/chat-rooms/3/messages',
      chatMessageJson(13, content: '안녕하세요'),
      status: 201,
    );

    final message = await service.sendMessage(3, content: '안녕하세요');

    expect(api.requests.single.data, {'content': '안녕하세요'});
    expect(message.messageId, 13);
    expect(message.type, 'TEXT');
    expect(message.content, '안녕하세요');
  });

  for (final (path, systemType) in [
    ('accept', 'ACCEPTED'),
    ('reject', 'REJECTED'),
  ]) {
    test('$path는 본문 없이 보내고 $systemType 시스템 메시지를 읽는다', () async {
      api.reply(
        'POST /api/v1/chat-rooms/3/$path',
        chatMessageJson(14, systemType: systemType),
      );

      final message = path == 'accept'
          ? await service.accept(3)
          : await service.reject(3);

      expect(api.requests.single.data, isNull);
      expect(message.type, 'SYSTEM');
      expect(message.systemType, systemType);
      expect(message.senderUserId, isNull);
      expect(message.content, isNull);
    });
  }

  test('읽음 처리는 PATCH read에 lastReadMessageId만 보내고 data 없는 200도 성공이다', () async {
    api.reply('PATCH /api/v1/chat-rooms/3/read', null);

    await service.markRead(3, 12);

    final request = api.requests.single;
    expect(request.method, 'PATCH');
    expect(request.path, '/api/v1/chat-rooms/3/read');
    expect(request.data, {'lastReadMessageId': 12});
  });

  test('읽음 처리는 응답 data에 무엇이 와도 새 안 읽은 수를 만들지 않는다', () async {
    api.reply('PATCH /api/v1/chat-rooms/3/read', {'unreadCount': 9});

    await expectLater(service.markRead(3, 12), completes);
  });

  test('메시지함 안 읽은 수는 없으면 null, 0과 양수는 그대로 읽는다', () async {
    Map<String, Object?> room(int id, Map<String, Object?> extra) => {
      'chatRoomId': id,
      'direction': 'RECEIVED',
      'inquiryStatus': 'PENDING',
      'counterpartBand': {'bandId': 2, 'name': '소음공장'},
      'lastActivityAt': '2026-11-29T14:00:00',
      ...extra,
    };
    api.reply('GET /api/v1/chat-rooms', {
      'content': [
        room(1, {}),
        room(2, {'unreadCount': null}),
        room(3, {'unreadCount': 0}),
        room(4, {'unreadCount': 3}),
        room(5, {'unreadCount': 3.0}),
      ],
      'hasNext': false,
    });

    final page = await service.fetchRooms(page: 1, size: 20);

    expect(page.content.map((room) => room.unreadCount), [null, null, 0, 3, 3]);
  });

  for (final bad in <Object>[-1, 1.5, '3', true]) {
    test('메시지함 안 읽은 수 $bad는 모름으로 넘기지 않고 FormatException이다', () async {
      api.reply('GET /api/v1/chat-rooms', {
        'content': [
          {
            'chatRoomId': 1,
            'direction': 'RECEIVED',
            'inquiryStatus': 'PENDING',
            'counterpartBand': {'bandId': 2, 'name': '소음공장'},
            'lastActivityAt': '2026-11-29T14:00:00',
            'unreadCount': bad,
          },
        ],
        'hasNext': false,
      });

      await expectLater(
        service.fetchRooms(page: 1, size: 20),
        throwsFormatException,
      );
    });

    test('방 상세 myLastReadMessageId $bad는 FormatException이다', () async {
      api.reply('GET /api/v1/chat-rooms/3', {
        ...chatDetailJson(),
        'myLastReadMessageId': bad,
      });

      await expectLater(service.fetchRoom(3), throwsFormatException);
    });
  }

  test('방 상세의 myLastReadMessageId는 없거나 null이면 null, 정수는 그대로 읽는다', () async {
    for (final (extra, expected) in <(Map<String, Object?>, int?)>[
      ({'myLastReadMessageId': 12}, 12),
      ({'myLastReadMessageId': 12.0}, 12),
      ({'myLastReadMessageId': null}, null),
      (<String, Object?>{}, null),
    ]) {
      api.reply('GET /api/v1/chat-rooms/3', {...chatDetailJson(), ...extra});
      expect((await service.fetchRoom(3)).myLastReadMessageId, expected);
    }
  });

  // 호출별로 명세가 적은 오류 코드 (Swagger 태그 채팅, docs/api/chat.md).
  final calls =
      <String, (String, Future<Object?> Function(ChatService), List<String>)>{
        '문의하기': (
          'POST /api/v1/chat-rooms/inquiries',
          (service) => service.createInquiry(recruitPostId: 11, bandId: 2),
          ['AUTH_005', 'RECRUIT_001', 'CHAT_002', 'CHAT_004', 'CHAT_006'],
        ),
        '메시지함': (
          'GET /api/v1/chat-rooms',
          (service) => service.fetchRooms(page: 1, size: 20),
          [],
        ),
        '방 상세': (
          'GET /api/v1/chat-rooms/3',
          (service) => service.fetchRoom(3),
          ['CHAT_001', 'AUTH_005'],
        ),
        '메시지 조회': (
          'GET /api/v1/chat-rooms/3/messages',
          (service) => service.fetchMessages(3, size: 30),
          ['CHAT_001', 'AUTH_005'],
        ),
        '메시지 보내기': (
          'POST /api/v1/chat-rooms/3/messages',
          (service) => service.sendMessage(3, content: '안녕하세요'),
          ['CHAT_001', 'AUTH_005', 'CHAT_005', 'COMMON_004'],
        ),
        '수락': (
          'POST /api/v1/chat-rooms/3/accept',
          (service) => service.accept(3),
          ['CHAT_001', 'AUTH_005', 'CHAT_003', 'CONCERT_001'],
        ),
        '방 나가기': (
          'POST /api/v1/chat-rooms/3/leave',
          (service) => service.leaveRoom(3),
          ['CHAT_001', 'AUTH_005'],
        ),
        '읽음 처리': (
          'PATCH /api/v1/chat-rooms/3/read',
          (service) => service.markRead(3, 12),
          ['CHAT_001', 'AUTH_005', 'COMMON_004'],
        ),
        '거절': (
          'POST /api/v1/chat-rooms/3/reject',
          (service) => service.reject(3),
          ['CHAT_001', 'AUTH_005', 'CHAT_003'],
        ),
      };
  const statusOf = {
    'CHAT_001': 404,
    'CHAT_002': 400,
    'CHAT_003': 409,
    'CHAT_004': 400,
    'CHAT_005': 400,
    'CHAT_006': 409,
    'RECRUIT_001': 404,
    'CONCERT_001': 404,
    'AUTH_005': 403,
    'AUTH_001': 401,
    'AUTH_002': 401,
    'AUTH_003': 401,
    'COMMON_004': 400,
  };
  for (final MapEntry(key: name, value: (route, call, codes))
      in calls.entries) {
    for (final code in [...codes, 'AUTH_001', 'AUTH_002', 'AUTH_003']) {
      test('$name 오류 $code는 상태와 코드를 담은 ApiException이 된다', () async {
        api.fail(route, statusOf[code]!, code);

        await expectLater(
          call(service),
          throwsA(
            isA<ApiException>()
                .having((error) => error.statusCode, 'status', statusOf[code])
                .having((error) => error.code, 'code', code),
          ),
        );
      });
    }
  }
}
