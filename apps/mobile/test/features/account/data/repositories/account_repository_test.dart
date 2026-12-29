import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/account/data/repositories/account_repository.dart';
import 'package:highfive/features/account/data/services/account_service.dart';
import 'package:highfive/features/account/models/account_failure.dart';
import 'package:highfive/features/account/models/withdrawal_check.dart';

class _LocalServer {
  _LocalServer._(this._server) {
    _server.listen(_handle);
  }

  static Future<_LocalServer> start() async =>
      _LocalServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  final requests = <({String method, String path})>[];
  int status = 200;
  Object? body = _ok({'withdrawable': true});

  String get baseUrl => 'http://${_server.address.host}:${_server.port}';

  Future<void> _handle(HttpRequest request) async {
    await request.drain<void>();
    requests.add((method: request.method, path: request.uri.path));
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    await request.response.close();
  }

  Future<void> close() => _server.close(force: true);
}

Map<String, Object?> _ok(Object? data) => {
  'status': 200,
  'code': 'COMMON_000',
  'data': data,
};

Map<String, Object?> _error(int status, String code) => {
  'status': status,
  'code': code,
  'message': 'x',
};

/// 실제 서비스·직렬화·실패 매핑을 루프백 서버로만 호출한다.
AccountRepository _repository(_LocalServer server) {
  final dio = Dio(BaseOptions(baseUrl: server.baseUrl));
  addTearDown(() => dio.close(force: true));
  return RemoteAccountRepository(AccountService(dio));
}

Matcher _failure(AccountFailureReason reason) => throwsA(
  isA<AccountFailure>().having((failure) => failure.reason, 'reason', reason),
);

void main() {
  late _LocalServer server;

  setUp(() async => server = await _LocalServer.start());
  tearDown(() => server.close());

  group('checkWithdrawal', () {
    test('탈퇴 확인 주소 하나만 묻고, 막는 항목과 함께 삭제될 밴드를 그대로 옮긴다', () async {
      server.body = _ok({
        'withdrawable': false,
        'blockers': [
          {
            'type': 'LEADER_HAS_MEMBERS',
            'bandId': 1,
            'bandName': '소음공장',
            'memberCount': 3,
            'concertId': null,
            'concertTitle': null,
          },
          {
            'type': 'CONCERT_NOT_ENDED',
            'bandId': 3,
            'bandName': '롹롹',
            'concertId': 9,
            'concertTitle': '겨울 합동공연',
          },
          {
            'type': 'REFUND_PENDING',
            'bandId': 3,
            'bandName': '롹롹',
            'concertId': 8,
            'concertTitle': '가을 합동공연',
          },
        ],
        'bandsToDelete': [
          {'bandId': 3, 'bandName': '롹롹'},
        ],
      });

      final check = await _repository(server).checkWithdrawal();

      expect(server.requests, [
        (method: 'GET', path: '/api/v1/users/me/withdrawal-check'),
      ]);
      expect(check.blocked, isTrue);
      expect(check.blockers, [
        (
          type: WithdrawalBlockerType.leaderHasMembers,
          bandId: 1,
          bandName: '소음공장',
          memberCount: 3,
          concertTitle: null,
        ),
        (
          type: WithdrawalBlockerType.concertNotEnded,
          bandId: 3,
          bandName: '롹롹',
          memberCount: null,
          concertTitle: '겨울 합동공연',
        ),
        (
          type: WithdrawalBlockerType.refundPending,
          bandId: 3,
          bandName: '롹롹',
          memberCount: null,
          concertTitle: '가을 합동공연',
        ),
      ]);
      expect(check.leaderBlockers.map((blocker) => blocker.bandId), [1]);
      expect(check.deletedBands, [(id: 3, name: '롹롹')]);
    });

    test('막는 항목이 없으면 탈퇴할 수 있다', () async {
      server.body = _ok({
        'withdrawable': true,
        'blockers': <Object>[],
        'bandsToDelete': <Object>[],
      });

      final check = await _repository(server).checkWithdrawal();

      expect(check.blocked, isFalse);
      expect(check.deletedBands, isEmpty);
    });

    test('모르는 이유도 막고, 막는다면서 항목이 없어도 막는다', () async {
      server.body = _ok({
        'withdrawable': false,
        'blockers': [
          {'type': 'NEW_REASON', 'bandId': 5, 'bandName': '새 밴드'},
        ],
      });
      final unknown = await _repository(server).checkWithdrawal();
      expect(unknown.blockers.single.type, WithdrawalBlockerType.unknown);

      server.body = _ok({'withdrawable': false});
      final empty = await _repository(server).checkWithdrawal();
      expect(empty.blocked, isTrue);
      expect(empty.blockers.single.type, WithdrawalBlockerType.unknown);
    });

    test('서버 오류·계약과 다른 응답은 unknown으로 던진다', () async {
      server
        ..status = 500
        ..body = _error(500, 'COMMON_500');
      await expectLater(
        _repository(server).checkWithdrawal(),
        _failure(AccountFailureReason.unknown),
      );

      server
        ..status = 200
        ..body = _ok({'withdrawable': 'yes'});
      await expectLater(
        _repository(server).checkWithdrawal(),
        _failure(AccountFailureReason.unknown),
      );
    });

    test('서버에 닿지 못하면 network로 던진다', () async {
      final repository = _repository(server);
      await server.close();

      await expectLater(
        repository.checkWithdrawal(),
        _failure(AccountFailureReason.network),
      );
    });
  });

  group('withdraw', () {
    test('DELETE /api/v1/users/me로 탈퇴한다', () async {
      server.body = _ok(<String, Object?>{});

      await _repository(server).withdraw();

      expect(server.requests, [(method: 'DELETE', path: '/api/v1/users/me')]);
    });

    test('막는 항목이 남았으면(USER_006) blocked로 던진다', () async {
      server
        ..status = 409
        ..body = _error(409, 'USER_006');

      await expectLater(
        _repository(server).withdraw(),
        _failure(AccountFailureReason.blocked),
      );
    });

    test('이미 탈퇴했거나 없는 회원(AUTH_004)이면 성공으로 본다', () async {
      server
        ..status = 404
        ..body = _error(404, 'AUTH_004');

      await expectLater(_repository(server).withdraw(), completes);
    });

    test('그 밖의 서버 오류는 unknown, 연결 실패는 network', () async {
      server
        ..status = 500
        ..body = _error(500, 'COMMON_500');
      await expectLater(
        _repository(server).withdraw(),
        _failure(AccountFailureReason.unknown),
      );

      final repository = _repository(server);
      await server.close();
      await expectLater(
        repository.withdraw(),
        _failure(AccountFailureReason.network),
      );
    });
  });
}
