import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/di.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/core/di/locator.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_favorite_repository.dart';
import 'package:highfive/features/recruitments/data/services/recruit_post_service.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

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

/// Swagger `RecruitPostSummaryResponse` 예시. 찜 목록은 isFavorite가 늘 true다.
const _post = {
  'recruitPostId': 7,
  'concertId': 3,
  'title': '소음공장 합동공연',
  'posterImageUrl': null,
  'genres': ['ROCK', 'INDIE'],
  'genreCustomName': null,
  'region': '서울 마포구',
  'performDate': '2026-12-20',
  'startTime': '19:00:00',
  'status': 'CLOSED',
  'deadline': '2026-12-10',
  'wantedCareerLevel': 'Y1_TO_3',
  'joinedTeamCount': 1,
  'recruitTeamCount': 3,
  'isFavorite': true,
  'isMine': false,
};

/// 실제 서비스·직렬화·실패 매핑을 루프백 서버로만 호출한다.
RecruitFavoriteRepository _repository(_LocalServer server) {
  final dio = Dio(BaseOptions(baseUrl: server.baseUrl));
  addTearDown(() => dio.close(force: true));
  return RemoteRecruitFavoriteRepository(RecruitPostService(dio));
}

Matcher _failure(RecruitPostFailureReason reason) => throwsA(
  isA<RecruitPostFailure>().having(
    (failure) => failure.reason,
    'reason',
    reason,
  ),
);

void main() {
  group('Remote', () {
    late _LocalServer server;

    setUp(() async => server = await _LocalServer.start());
    tearDown(() => server.close());

    test('내 찜 목록 주소로 page·size를 보낸다', () async {
      await _repository(server).fetchFavorites(page: 2);

      final request = server.requests.single;
      expect(request.method, 'GET');
      expect(request.uri.path, '/api/v1/users/me/recruit-post-favorites');
      expect(request.uri.queryParametersAll, {
        'page': ['2'],
        'size': ['${RecruitFavoriteRepository.pageSize}'],
      });
    });

    test('카드 값으로 바꾸고 마감 공고는 마감으로 남긴다', () async {
      server.body = _page([_post], hasNext: true);

      final page = await _repository(server).fetchFavorites(page: 1);

      expect(page.hasNext, isTrue);
      expect(page.totalCount, 1);
      final post = page.items.single;
      expect(post.recruitPostId, 7);
      expect(post.title, '소음공장 합동공연');
      expect(post.genres, [RecruitGenre.rock, RecruitGenre.indie]);
      expect(post.closed, isTrue);
      expect(post.favorite, isTrue);
      expect(post.careerLevel, RecruitCareerLevel.oneToThreeYears);
    });

    test('서버 오류는 failed로 던진다', () async {
      server
        ..status = 500
        ..body = {'status': 500, 'code': 'COMMON_500', 'message': 'x'};

      await expectLater(
        _repository(server).fetchFavorites(page: 1),
        _failure(RecruitPostFailureReason.failed),
      );
    });

    test('계약과 다른 응답도 failed로 던진다', () async {
      server.body = {'data': 'oops'};

      await expectLater(
        _repository(server).fetchFavorites(page: 1),
        _failure(RecruitPostFailureReason.failed),
      );
    });

    test('찜은 PUT, 해제는 DELETE', () async {
      final repository = _repository(server);

      await repository.setFavorite(7, favorite: true);
      await repository.setFavorite(7, favorite: false);

      expect(
        [
          for (final request in server.requests)
            (request.method, request.uri.path),
        ],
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
        _repository(server).setFavorite(7, favorite: false),
        _failure(RecruitPostFailureReason.postMissing),
      );
    });
  });

  group('DI', () {
    setUp(() {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
    });
    tearDown(() => getIt.reset());

    for (final flavor in Flavor.values) {
      test('${flavor.name}는 실서버 찜 목록을 쓴다', () {
        setupDi(AppEnv.forFlavorName(flavor.name));

        expect(
          getIt<RecruitFavoriteRepository>(),
          isA<RemoteRecruitFavoriteRepository>(),
        );
      });
    }
  });
}
