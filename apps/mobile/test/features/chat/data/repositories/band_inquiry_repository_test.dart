import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/chat/data/repositories/remote_chat_repository.dart';
import 'package:highfive/features/chat/data/services/chat_service.dart';
import 'package:highfive/features/chat/models/chat_room.dart';

import '../chat_api_stub.dart';

const _memberships = 'GET /api/v1/users/me/bands';
const _create = 'POST /api/v1/chat-rooms/band-inquiries';

Map<String, Object?> _band(int id, {bool leader = false}) => {
  'bandId': id,
  'role': leader ? 'LEADER' : 'MEMBER',
  'name': '밴드$id',
  'inviteCode': '가입에만 쓰이는 값',
  'profileImageUrl': null,
};

Matcher _failure(ChatFailure reason) => throwsA(
  isA<ChatException>().having((error) => error.reason, 'reason', reason),
);

void main() {
  late ChatApiStub api;
  late RemoteChatRepository repository;

  setUp(() {
    api = ChatApiStub();
    repository = RemoteChatRepository(
      service: ChatService(chatTestDio(api)),
      myBands: chatTestMemberships(api),
      socket: FakeChatSocket(),
      readAccessToken: () async => null,
      expiry: SessionExpiry(),
    );
    addTearDown(repository.dispose);
  });

  for (final status in [200, 201]) {
    test('문의 생성 $status 응답의 기존 방 또는 새 방으로 이동한다', () async {
      api
        ..reply(_memberships, {
          'bands': [_band(1), _band(2, leader: true)],
        })
        ..reply(_create, {
          'chatRoomId': 42,
          'created': status == 201,
        }, status: status);

      final roomId = await repository.createBandInquiry(
        targetBandId: 3,
        bandId: 2,
      );
      expect(roomId, '42');
      expect(api.requestsTo(_create).single.data, {
        'targetBandId': 3,
        'bandId': 2,
      });
    });
  }

  test('목록을 연 뒤 대표자 변경 또는 대상 밴드에 합류하면 요청하지 않는다', () async {
    api.reply(_memberships, {
      'bands': [_band(2, leader: true)],
    });
    expect((await repository.fetchInquiryBands()).single.isLeader, isTrue);
    api.reply(_memberships, {
      'bands': [_band(2)],
    });
    await expectLater(
      repository.createBandInquiry(targetBandId: 3, bandId: 2),
      _failure(ChatFailure.forbidden),
    );

    api.reply(_memberships, {
      'bands': [_band(2, leader: true), _band(3)],
    });
    await expectLater(
      repository.createBandInquiry(targetBandId: 3, bandId: 2),
      _failure(ChatFailure.ownBand),
    );
    expect(api.requestsTo(_create), isEmpty);
  });

  test('같은 밴드 쌍의 중복 요청은 하나로 모으고 충돌 시 기존 방을 한 번 재조회한다', () async {
    final memberships = api.hold(_memberships);
    api
      ..fail(_create, 409, 'CHAT_006')
      ..reply(_create, {'chatRoomId': 42, 'created': false});

    final first = repository.createBandInquiry(targetBandId: 3, bandId: 2);
    final duplicate = repository.createBandInquiry(targetBandId: 3, bandId: 2);
    memberships.complete({
      'bands': [_band(2, leader: true)],
    });
    expect(await Future.wait([first, duplicate]), ['42', '42']);
    expect(api.requestsTo(_memberships), hasLength(1));
    expect(api.requestsTo(_create), hasLength(2));
  });

  test('같은 조회를 기다리는 화면 중 닫힌 문의만 취소한다', () async {
    final memberships = api.hold(_memberships);
    api.reply(_create, {'chatRoomId': 42, 'created': true});
    var firstOpen = true;
    final first = repository.createBandInquiry(
      targetBandId: 3,
      bandId: 2,
      canSubmit: () => firstOpen,
    );
    final second = repository.createBandInquiry(
      targetBandId: 3,
      bandId: 2,
      canSubmit: () => true,
    );
    firstOpen = false;
    memberships.complete({
      'bands': [_band(2, leader: true)],
    });
    expect(await Future.wait([first, second]), [null, '42']);
    expect(api.requestsTo(_memberships), hasLength(1));
    expect(api.requestsTo(_create), hasLength(1));
  });

  test('없는 밴드·자기 밴드의 서버 결정을 그대로 알린다', () async {
    api
      ..reply(_memberships, {
        'bands': [_band(2, leader: true)],
      })
      ..fail(_create, 404, 'BAND_004')
      ..fail(_create, 400, 'CHAT_002');

    await expectLater(
      repository.createBandInquiry(targetBandId: 3, bandId: 2),
      _failure(ChatFailure.bandMissing),
    );
    await expectLater(
      repository.createBandInquiry(targetBandId: 3, bandId: 2),
      _failure(ChatFailure.ownBand),
    );
  });

  test('형식이 틀린 권한 또는 방 ID로 문의방을 열지 않는다', () async {
    api.reply(_memberships, {
      'bands': [_band(2), _band(2, leader: true)],
    });
    await expectLater(
      repository.createBandInquiry(targetBandId: 3, bandId: 2),
      throwsFormatException,
    );
    expect(api.requestsTo(_create), isEmpty);

    api
      ..reply(_memberships, {
        'bands': [_band(2, leader: true)],
      })
      ..reply(_create, {'chatRoomId': 1.5, 'created': true});
    await expectLater(
      repository.createBandInquiry(targetBandId: 3, bandId: 2),
      throwsFormatException,
    );
  });

  test('대표자 조회 도중 로그아웃하면 문의를 보내지 않는다', () async {
    final started = Completer<void>();
    final pending = api.hold(_memberships, requested: started);
    final rejected = expectLater(
      repository.createBandInquiry(targetBandId: 3, bandId: 2),
      _failure(ChatFailure.sessionEnded),
    );
    await started.future.timeout(chatTestTimeout);
    repository.dispose();
    pending.complete({
      'bands': [_band(2, leader: true)],
    });
    await rejected;
    expect(api.requestsTo(_create), isEmpty);
  });

  test('문의 전송 도중 로그아웃하면 늦게 온 방 ID를 버린다', () async {
    final started = Completer<void>();
    api.reply(_memberships, {
      'bands': [_band(2, leader: true)],
    });
    final pending = api.hold(_create, requested: started);
    final rejected = expectLater(
      repository.createBandInquiry(targetBandId: 3, bandId: 2),
      _failure(ChatFailure.sessionEnded),
    );
    await started.future.timeout(chatTestTimeout);
    repository.dispose();
    pending.complete({'chatRoomId': 42, 'created': true});
    await rejected;
  });
}
