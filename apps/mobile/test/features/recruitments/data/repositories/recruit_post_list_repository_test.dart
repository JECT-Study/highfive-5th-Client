import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_list_repository.dart';
import 'package:highfive/features/recruitments/data/services/recruit_post_service.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_filter.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';

class _LocalServer {
  _LocalServer._(this._server) {
    _server.listen(_handle);
  }

  static Future<_LocalServer> start() async =>
      _LocalServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  final requests = <({String method, Uri uri})>[];
  int status = 200;
  Object? body = _page([]);

  String get baseUrl => 'http://${_server.address.host}:${_server.port}';

  Future<void> _handle(HttpRequest request) async {
    await request.drain<void>();
    requests.add((method: request.method, uri: request.uri));
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    await request.response.close();
  }

  Future<void> close() => _server.close(force: true);
}

Map<String, Object?> _page(List<Object?> content, {bool hasNext = false}) => {
  'status': 200,
  'code': 'COMMON_000',
  'data': {
    'content': content,
    'page': 1,
    'size': 20,
    'totalElements': content.length,
    'totalPages': 1,
    'hasNext': hasNext,
  },
};

const _post = {
  'recruitPostId': 7,
  'concertId': 3,
  'title': '소음공장 합동공연',
  'posterImageUrl': null,
  'genres': ['ROCK', 'INDIE', 'NEW_GENRE'],
  'region': '서울 마포구',
  'performDate': '2026-12-20',
  'startTime': '19:00:00',
  'status': 'RECRUITING',
  'deadline': '2026-12-10',
  'wantedCareerLevel': 'Y1_TO_3',
  'joinedTeamCount': 1,
  'recruitTeamCount': 3,
  'isFavorite': true,
  'isMine': false,
};

/// 실제 서비스·직렬화·실패 매핑을 루프백 서버로만 호출한다.
RecruitPostListRepository _repository(_LocalServer server) {
  final dio = Dio(BaseOptions(baseUrl: server.baseUrl));
  addTearDown(() => dio.close(force: true));
  return RemoteRecruitPostListRepository(RecruitPostService(dio));
}

void main() {
  late _LocalServer server;

  setUp(() async => server = await _LocalServer.start());
  tearDown(() => server.close());

  group('fetchPage', () {
    test('빈 조건은 page·size만 보낸다', () async {
      await _repository(server).fetchPage(const RecruitPostFilter(), page: 1);

      final uri = server.requests.single.uri;
      expect(uri.path, '/api/v1/recruit-posts');
      expect(uri.queryParametersAll, {
        'page': ['1'],
        'size': ['20'],
      });
    });

    test('여러 장르·기간은 같은 이름을 반복해 보낸다', () async {
      await _repository(server).fetchPage(
        const RecruitPostFilter(
          region: RecruitRegion(code: 'SEOUL', name: '서울'),
          genres: {RecruitGenre.rock, RecruitGenre.indie},
          careerLevels: {RecruitCareerLevel.oneToThreeYears},
          keyword: '  소음  ',
          hideClosed: true,
        ),
        page: 2,
      );

      final query = server.requests.single.uri.queryParametersAll;
      expect(query['region'], ['SEOUL']);
      expect(query['genre'], unorderedEquals(['ROCK', 'INDIE']));
      expect(query['careerLevel'], ['Y1_TO_3']);
      expect(query['keyword'], ['소음']);
      expect(query['hideClosed'], ['true']);
      expect(query['page'], ['2']);
    });

    test('50자 넘는 검색어는 잘라 보낸다', () async {
      await _repository(server)
          .fetchPage(RecruitPostFilter(keyword: 'a' * 60), page: 1);

      expect(server.requests.single.uri.queryParameters['keyword'], 'a' * 50);
    });

    test('카드 값으로 바꾸고 모르는 장르는 뺀다', () async {
      server.body = _page([_post], hasNext: true);

      final page = await _repository(server)
          .fetchPage(const RecruitPostFilter(), page: 1);

      expect(page.hasNext, isTrue);
      expect(page.totalCount, 1);
      final post = page.items.single;
      expect(post.recruitPostId, 7);
      expect(post.genres, [RecruitGenre.rock, RecruitGenre.indie]);
      expect(post.region, '서울 마포구');
      expect(post.performDate, '2026-12-20');
      expect(post.closed, isFalse);
      expect(post.deadline, DateTime(2026, 12, 10));
      expect(post.careerLevel, RecruitCareerLevel.oneToThreeYears);
      expect(post.remainingTeamCount, 2);
      expect(post.favorite, isTrue);
      expect(post.posterImageUrl, isNull);
    });

    test('서버 오류는 failed로 던진다', () async {
      server
        ..status = 500
        ..body = {'status': 500, 'code': 'COMMON_001', 'message': 'x'};

      await expectLater(
        _repository(server).fetchPage(const RecruitPostFilter(), page: 1),
        throwsA(
          isA<RecruitPostFailure>().having(
            (failure) => failure.reason,
            'reason',
            RecruitPostFailureReason.failed,
          ),
        ),
      );
    });

    test('계약과 다른 응답도 failed로 던진다', () async {
      server.body = {'status': 200, 'data': null};

      await expectLater(
        _repository(server).fetchPage(const RecruitPostFilter(), page: 1),
        throwsA(isA<RecruitPostFailure>()),
      );
    });
  });

  group('fetchBandPage', () {
    test('팀 검색 주소로 같은 조건을 보내고, 마감 숨기기는 보내지 않는다', () async {
      server.body = {
        'status': 200,
        'data': {
          'content': [
            {
              'bandId': 4,
              'name': '소음공장',
              'profileImageUrl': '',
              'genres': ['PUNK'],
              'careerLevel': 'OVER_5Y',
              'region': 'SEOUL',
              'memberCount': 5,
            },
          ],
          'hasNext': false,
          'totalElements': 1,
        },
      };

      final page = await _repository(server).fetchBandPage(
        const RecruitPostFilter(
          genres: {RecruitGenre.punk},
          keyword: ' 소음 ',
          hideClosed: true,
        ),
        page: 1,
      );

      final uri = server.requests.single.uri;
      expect(uri.path, '/api/v1/recruit-posts/bands');
      expect(uri.queryParametersAll['genre'], ['PUNK']);
      expect(uri.queryParameters['keyword'], '소음');
      expect(uri.queryParameters.containsKey('hideClosed'), isFalse);
      final band = page.items.single;
      expect(band.name, '소음공장');
      expect(band.profileImageUrl, isNull);
      expect(band.careerLabel, '5년 이상');
      expect(band.regionCode, 'SEOUL');
      expect(band.memberCount, 5);
      expect(page.totalCount, 1);
    });
  });

  group('fetchRegions', () {
    test('지역 코드만 묻고 한 번 받으면 다시 묻지 않는다', () async {
      server.body = {
        'status': 200,
        'data': {
          'REGION': [
            {'code': 'SEOUL', 'name': '서울'},
            {'code': 'BUSAN', 'name': '부산'},
          ],
        },
      };
      final repository = _repository(server);

      final first = await repository.fetchRegions();
      final second = await repository.fetchRegions();

      expect(first, const [
        RecruitRegion(code: 'SEOUL', name: '서울'),
        RecruitRegion(code: 'BUSAN', name: '부산'),
      ]);
      expect(second, first);
      expect(server.requests, hasLength(1));
      expect(server.requests.single.uri.queryParameters, {'types': 'REGION'});
    });
  });

  group('setFavorite', () {
    test('찜은 PUT, 해제는 DELETE', () async {
      final repository = _repository(server);

      await repository.setFavorite(7, favorite: true);
      await repository.setFavorite(7, favorite: false);

      expect(
        server.requests.map((request) => (request.method, request.uri.path)),
        [
          ('PUT', '/api/v1/recruit-posts/7/favorite'),
          ('DELETE', '/api/v1/recruit-posts/7/favorite'),
        ],
      );
    });

    test('없는 공고(RECRUIT_001)는 postMissing', () async {
      server
        ..status = 404
        ..body = {'status': 404, 'code': 'RECRUIT_001', 'message': 'x'};

      await expectLater(
        _repository(server).setFavorite(7, favorite: true),
        throwsA(
          isA<RecruitPostFailure>().having(
            (failure) => failure.reason,
            'reason',
            RecruitPostFailureReason.postMissing,
          ),
        ),
      );
    });
  });
}
