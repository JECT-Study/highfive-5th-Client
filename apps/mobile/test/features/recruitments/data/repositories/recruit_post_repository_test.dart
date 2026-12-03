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

  group('수정·마감·삭제', () {
    Map<String, Object?> detail({
      String status = 'RECRUITING',
      String? performDate = '2026-12-20',
      String careerLevel = 'Y1_TO_3',
    }) => {
      'status': 200,
      'code': 'COMMON_000',
      'data': {
        'recruitPostId': 5,
        'status': status,
        'deadline': '2026-12-01',
        'wantedCareerLevel': careerLevel,
        'teamTypes': ['ORIGINAL_SONGS', 'NEW_CODE', 'FIRST_PERFORMANCE'],
        'description': '소개',
        'joinedTeamCount': 1,
        'recruitTeamCount': 3,
        'concert': {'concertId': 12, 'performDate': performDate},
        'teams': <Object?>[],
        'isFavorite': false,
        'isMine': false,
        'canInquire': true,
      },
    };

    test('공고 GET을 수정 폼 값으로 옮기고 모르는 코드는 뺀다', () async {
      server
        ..status = 200
        ..body = detail();

      final post = await _repository(server).fetchEditable(5);

      expect(server.requests.single.method, 'GET');
      expect(server.requests.single.path, '/api/v1/recruit-posts/5');
      expect(post.recruitPostId, 5);
      expect(post.closed, isFalse);
      expect(post.draft.careerLevel, RecruitCareerLevel.oneToThreeYears);
      expect(post.draft.teamTypes, {
        RecruitTeamType.firstPerformance,
        RecruitTeamType.originalSongs,
      });
      expect(post.draft.deadline, DateTime(2026, 12, 1));
      expect(post.draft.description, '소개');
      expect(post.performDate, DateTime(2026, 12, 20));
    });

    test('마감 공고·미정 공연·모르는 연주 기간을 그대로 알린다', () async {
      server
        ..status = 200
        ..body = detail(status: 'CLOSED', performDate: null, careerLevel: 'X');

      final post = await _repository(server).fetchEditable(5);

      expect(post.closed, isTrue);
      expect(post.performDate, isNull);
      expect(post.draft.careerLevel, isNull);
    });

    test('다른 공고의 응답은 받지 않는다', () async {
      server
        ..status = 200
        ..body = detail();

      await expectLater(
        _repository(server).fetchEditable(6),
        throwsA(
          isA<RecruitPostFailure>().having(
            (failure) => failure.reason,
            'reason',
            RecruitPostFailureReason.failed,
          ),
        ),
      );
    });

    test('수정은 작성과 같은 본문으로 PUT 한다', () async {
      server
        ..status = 200
        ..body = {
          'status': 200,
          'code': 'COMMON_000',
          'data': <String, Object?>{},
        };

      await _repository(server).update(5, _draft);

      final request = server.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, '/api/v1/recruit-posts/5');
      expect(request.body, containsPair('wantedCareerLevel', 'Y1_TO_3'));
      expect(request.body, containsPair('deadline', '2026-12-01'));
    });

    test('마감은 POST close, 삭제는 DELETE로 보낸다', () async {
      server
        ..status = 200
        ..body = {
          'status': 200,
          'code': 'COMMON_000',
          'data': <String, Object?>{},
        };

      await _repository(server).close(5);
      await _repository(server).delete(5);

      expect(server.requests.map((request) => (request.method, request.path)), [
        ('POST', '/api/v1/recruit-posts/5/close'),
        ('DELETE', '/api/v1/recruit-posts/5'),
      ]);
    });

    test('없는 공고·마감된 공고 오류를 이유로 옮긴다', () async {
      Future<RecruitPostFailureReason> reasonOf(int status, String code) async {
        server
          ..status = status
          ..body = {'code': code};
        try {
          await _repository(server).close(5);
        } on RecruitPostFailure catch (failure) {
          return failure.reason;
        }
        fail('실패해야 한다');
      }

      expect(
        await reasonOf(404, 'RECRUIT_001'),
        RecruitPostFailureReason.postMissing,
      );
      expect(
        await reasonOf(400, 'RECRUIT_004'),
        RecruitPostFailureReason.postClosed,
      );
    });
  });

  group('상세·찜', () {
    Map<String, Object?> detail({
      String status = 'RECRUITING',
      bool canInquire = true,
      Map<String, Object?> concert = const {
        'concertId': 12,
        'title': '소음공장 합동공연',
        'genres': ['ROCK', 'NEW_GENRE', 'INDIE'],
        'performDate': '2026-10-12',
        'startTime': '19:00:00',
        'endTime': '21:00:00',
        'place': '홍대 놀이터',
        'address': '서울 마포구 와우산로 00 지하 1층',
        'region': '서울 마포구',
        'rentalFee': 600000,
        'posterImageUrl': 'https://example.com/poster.png',
      },
    }) => {
      'status': 200,
      'code': 'COMMON_000',
      'data': {
        'recruitPostId': 5,
        'status': status,
        'deadline': '2026-12-01',
        'wantedCareerLevel': 'Y1_TO_3',
        'teamTypes': ['ACTIVE', 'NEW_CODE', 'FIRST_PERFORMANCE'],
        'description': '소개',
        'joinedTeamCount': 2,
        'recruitTeamCount': 3,
        'concert': concert,
        'teams': [
          {
            'isHost': true,
            'band': {
              'bandId': 1,
              'name': '소음공장',
              'profileImageUrl': 'https://example.com/band.png',
              'genres': ['ROCK'],
              'memberCount': 4,
            },
            'setlist': <Object?>[],
          },
          {
            'isHost': false,
            'band': {'bandId': 2, 'name': '오프비트', 'profileImageUrl': ''},
            'setlist': <Object?>[],
          },
        ],
        'isFavorite': true,
        'isMine': true,
        'canInquire': canInquire,
      },
    };

    test('공고 GET을 상세 화면 값으로 옮기고 모르는 코드는 뺀다', () async {
      server
        ..status = 200
        ..body = detail();

      final post = await _repository(server).fetchDetail(5);

      expect(server.requests.single.method, 'GET');
      expect(server.requests.single.path, '/api/v1/recruit-posts/5');
      expect(post.closed, isFalse);
      expect(post.deadline, '2026-12-01');
      expect(post.careerLevel, RecruitCareerLevel.oneToThreeYears);
      // 서버 순서를 따른다.
      expect(post.teamTypes, [
        RecruitTeamType.active,
        RecruitTeamType.firstPerformance,
      ]);
      expect(post.concert.title, '소음공장 합동공연');
      expect(post.concert.genres, ['록', '인디']);
      expect(post.concert.startTime, '19:00:00');
      expect(post.concert.address, '서울 마포구 와우산로 00 지하 1층');
      expect(post.concert.region, '서울 마포구');
      expect(post.teams.map((team) => (team.name, team.host)), [
        ('소음공장', true),
        ('오프비트', false),
      ]);
      // 빈 사진 주소는 사진이 없는 것으로 본다.
      expect(post.teams.last.profileImageUrl, isNull);
      expect(post.favorite, isTrue);
      expect(post.mine, isTrue);
      expect(post.canInquire, isTrue);
    });

    test('확정 팀은 주최 팀을 더하고 팀당 대관비는 전체 팀 수로 나눈다', () async {
      server
        ..status = 200
        ..body = detail();

      final post = await _repository(server).fetchDetail(5);

      expect(post.confirmedTeamCount, 3);
      expect(post.remainingTeamCount, 1);
      expect(post.rentalFeePerTeam, 150000);
    });

    test('마감 공고는 서버 값과 상관없이 문의하기를 막는다', () async {
      server
        ..status = 200
        ..body = detail(status: 'CLOSED');

      final post = await _repository(server).fetchDetail(5);

      expect(post.closed, isTrue);
      expect(post.canInquire, isFalse);
    });

    test('정해지지 않은 공연 값은 null로 둔다', () async {
      server
        ..status = 200
        ..body = detail(
          concert: {'concertId': 12, 'title': '제목', 'place': ' '},
        );

      final post = await _repository(server).fetchDetail(5);

      expect(post.concert.performDate, isNull);
      expect(post.concert.place, isNull);
      expect(post.concert.genres, isEmpty);
      expect(post.rentalFeePerTeam, isNull);
    });

    test('없는 공고는 postMissing으로 알린다', () async {
      server
        ..status = 404
        ..body = {'code': 'RECRUIT_001'};

      await expectLater(
        _repository(server).fetchDetail(5),
        throwsA(
          isA<RecruitPostFailure>().having(
            (failure) => failure.reason,
            'reason',
            RecruitPostFailureReason.postMissing,
          ),
        ),
      );
    });

    test('찜은 PUT, 찜 해제는 DELETE로 보낸다', () async {
      server
        ..status = 200
        ..body = {
          'status': 200,
          'code': 'COMMON_000',
          'data': <String, Object?>{},
        };

      await _repository(server).setFavorite(5, favorite: true);
      await _repository(server).setFavorite(5, favorite: false);

      expect(server.requests.map((request) => (request.method, request.path)), [
        ('PUT', '/api/v1/recruit-posts/5/favorite'),
        ('DELETE', '/api/v1/recruit-posts/5/favorite'),
      ]);
    });
  });
}
