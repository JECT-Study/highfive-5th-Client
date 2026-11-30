import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/data/services/recruit_post_service.dart';
import 'package:highfive/features/recruitments/models/recruit_post_draft.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';

class _LocalServer {
  _LocalServer._(this._server) {
    _server.listen(_handle);
  }

  static Future<_LocalServer> start() async =>
      _LocalServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  final requests = <({String method, String path, Object? body})>[];
  int status = 201;
  Object? body = {
    'status': 201,
    'code': 'COMMON_000',
    'data': {'recruitPostId': 5},
  };

  String get baseUrl => 'http://${_server.address.host}:${_server.port}';

  Future<void> _handle(HttpRequest request) async {
    final text = await utf8.decoder.bind(request).join();
    requests.add((
      method: request.method,
      path: request.uri.path,
      body: text.isEmpty ? null : jsonDecode(text),
    ));
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    await request.response.close();
  }

  Future<void> close() => _server.close(force: true);
}

/// 실제 POST 서비스·직렬화·실패 매핑을 루프백 서버로만 호출한다.
RecruitPostRepository _repository(_LocalServer server) {
  final dio = Dio(
    BaseOptions(baseUrl: server.baseUrl, contentType: Headers.jsonContentType),
  );
  addTearDown(() => dio.close(force: true));
  return RemoteRecruitPostRepository(RecruitPostService(dio));
}

final _draft = RecruitPostDraft(
  careerLevel: RecruitCareerLevel.oneToThreeYears,
  // 고른 순서와 상관없이 칩 순서로 보낸다.
  teamTypes: const {
    RecruitTeamType.originalSongs,
    RecruitTeamType.firstPerformance,
  },
  deadline: DateTime(2026, 12, 1),
  description: '  12월 홍대에서 함께할 팀을 찾습니다.  ',
);

Future<RecruitPostFailure> _failureFor(
  _LocalServer server,
  int status,
  Map<String, Object?> body,
) async {
  server
    ..status = status
    ..body = body;
  try {
    await _repository(server).create(12, _draft);
  } on RecruitPostFailure catch (failure) {
    return failure;
  }
  fail('실패해야 한다');
}

void main() {
  late _LocalServer server;
  setUp(() async => server = await _LocalServer.start());
  tearDown(() => server.close());

  test('명세 경로로 코드·날짜·다듬은 소개를 보내고 새 공고 ID를 돌려준다', () async {
    final id = await _repository(server).create(12, _draft);

    expect(id, 5);
    final request = server.requests.single;
    expect(request.method, 'POST');
    expect(request.path, '/api/v1/concerts/12/recruit-posts');
    expect(request.body, {
      'wantedCareerLevel': 'Y1_TO_3',
      'teamTypes': ['FIRST_PERFORMANCE', 'ORIGINAL_SONGS'],
      'deadline': '2026-12-01',
      'description': '12월 홍대에서 함께할 팀을 찾습니다.',
    });
  });

  test('성공 응답에 공고 ID가 없으면 일반 실패로 본다', () async {
    final failure = await _failureFor(server, 201, {
      'status': 201,
      'code': 'COMMON_000',
      'data': <String, Object?>{},
    });
    expect(failure.reason, RecruitPostFailureReason.failed);
  });

  test('마감일 오류 코드는 마감일 칸 문제로 옮긴다', () async {
    expect((await _failureFor(server, 400, {'code': 'RECRUIT_003'})).issues, {
      RecruitPostField.deadline: RecruitPostIssue.pastDate,
    });
    expect((await _failureFor(server, 400, {'code': 'RECRUIT_005'})).issues, {
      RecruitPostField.deadline: RecruitPostIssue.afterPerformDate,
    });
  });

  test('공연·공고 상태 오류 코드를 이유로 옮긴다', () async {
    final cases = {
      (409, 'RECRUIT_002'): RecruitPostFailureReason.alreadyExists,
      (400, 'RECRUIT_006'): RecruitPostFailureReason.concertEnded,
      (404, 'CONCERT_001'): RecruitPostFailureReason.concertMissing,
      (403, 'AUTH_005'): RecruitPostFailureReason.forbidden,
      (400, 'COMMON_001'): RecruitPostFailureReason.failed,
      (500, 'COMMON_500'): RecruitPostFailureReason.failed,
    };
    for (final MapEntry(key: (status, code), value: reason) in cases.entries) {
      final failure = await _failureFor(server, status, {'code': code});
      expect(failure.reason, reason, reason: code);
    }
  });

  test('COMMON_004의 errors[]를 입력칸별 서버 문구로 옮긴다', () async {
    final failure = await _failureFor(server, 400, {
      'code': 'COMMON_004',
      'errors': [
        {'field': 'description', 'reason': '500자 이하'},
        {'field': 'teamTypes[0]', 'reason': '필수'},
        {'field': 'unknown', 'reason': '무시'},
      ],
    });

    expect(failure.reason, RecruitPostFailureReason.invalid);
    expect(failure.issues, {
      RecruitPostField.description: RecruitPostIssue.rejected,
      RecruitPostField.teamTypes: RecruitPostIssue.rejected,
    });
    expect(failure.serverReasons, {
      RecruitPostField.description: '500자 이하',
      RecruitPostField.teamTypes: '필수',
    });
  });

  test('COMMON_004에 아는 칸이 없으면 일반 실패로 본다', () async {
    final failure = await _failureFor(server, 400, {'code': 'COMMON_004'});
    expect(failure.reason, RecruitPostFailureReason.failed);
  });
}
