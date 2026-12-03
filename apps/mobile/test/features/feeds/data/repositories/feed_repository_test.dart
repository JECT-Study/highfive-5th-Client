import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/feeds/data/repositories/feed_repository.dart';
import 'package:highfive/features/feeds/data/services/feed_service.dart';
import 'package:highfive/features/feeds/models/feed_failure.dart';
import 'package:highfive/features/feeds/models/feed_post.dart';
import 'package:highfive/features/feeds/models/feed_post_draft.dart';

/// 경로별로 정해 둔 응답을 돌려주는 루프백 서버.
class _LocalServer {
  _LocalServer._(this._server) {
    _server.listen(_handle);
  }

  static Future<_LocalServer> start() async =>
      _LocalServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  final requests =
      <({String method, String path, Object? body, String query})>[];

  /// 있으면 응답을 보내기 전에 기다린다 (응답이 늦게 오는 경우).
  Completer<void>? gate;

  /// `METHOD /path` → (상태, 본문). 없으면 200 `data: {}`.
  final responses = <String, (int, Object?)>{};

  String get baseUrl => 'http://${_server.address.host}:${_server.port}';

  Future<void> _handle(HttpRequest request) async {
    final text = await utf8.decoder.bind(request).join();
    requests.add((
      method: request.method,
      path: request.uri.path,
      body: text.isEmpty ? null : jsonDecode(text),
      query: request.uri.query,
    ));
    await gate?.future;
    final (status, body) =
        responses['${request.method} ${request.uri.path}'] ??
        (200, {'data': <String, Object?>{}});
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    await request.response.close();
  }

  Future<void> close() => _server.close(force: true);
}

const _concertId = 5;
const _bands = [FeedBand(bandId: 7, name: '오프비트')];
const _draft = FeedPostDraft(title: '  리허설 공지  ', body: ' 토요일 3시 ');

void main() {
  late _LocalServer server;
  late SessionFeedRepository repository;

  setUp(() async {
    server = await _LocalServer.start();
    final dio = Dio(
      BaseOptions(
        baseUrl: server.baseUrl,
        contentType: Headers.jsonContentType,
      ),
    );
    addTearDown(() => dio.close(force: true));
    addTearDown(server.close);
    server.responses
      ..['POST /api/v1/concerts/$_concertId/feeds'] = (
        201,
        {
          'data': {'feedId': 11},
        },
      )
      ..['GET /api/v1/users/me'] = (
        200,
        {
          'data': {'id': 1, 'nickname': '리자', 'profileImageUrl': ''},
        },
      );
    repository = SessionFeedRepository(
      FeedService(dio),
      isLocalConcert: (concertId) => concertId == 990100,
      clock: () => DateTime(2026, 12, 3, 12),
    );
    addTearDown(repository.close);
  });

  test('글을 쓰면 서버에 보내고 내 글로 목록 맨 위에 둔다', () async {
    final changes = <int>[];
    repository.changes.listen(changes.add);

    final feedId = await repository.create(
      _concertId,
      _draft.copyWith(
        visibility: FeedVisibility.team,
        bandIds: {9, 7},
        photoPaths: ['/tmp/a.jpg'],
        linkUrls: [' https://youtu.be/x '],
      ),
      bands: _bands,
    );

    expect(feedId, 11);
    final request = server.requests.first;
    expect(request.method, 'POST');
    expect(request.body, {
      'isNotice': false,
      'visibility': 'TEAM',
      'bandIds': [7, 9],
      'title': '리허설 공지',
      'body': '토요일 3시',
      // 업로드 API가 가짜라 사진 키는 비워 보낸다.
      'imageFileKeys': <String>[],
      'linkUrls': ['https://youtu.be/x'],
    });
    final posts = await repository.fetchFeed(_concertId);
    expect(posts.single.feedId, 11);
    expect(posts.single.isMine, isTrue);
    expect(posts.single.author.nickname, '리자');
    expect(posts.single.author.profileImageUrl, isNull);
    expect(posts.single.bands.single.name, '오프비트');
    expect(posts.single.photoPaths, ['/tmp/a.jpg']);
    await Future<void>.delayed(Duration.zero);
    expect(changes, [_concertId]);
  });

  test('전체 공개 글은 밴드 ID를 보내지 않는다', () async {
    await repository.create(
      _concertId,
      _draft.copyWith(bandIds: {7}),
      bands: _bands,
    );
    expect(
      (server.requests.first.body! as Map).containsKey('bandIds'),
      isFalse,
    );
  });

  test('목업 공연의 글은 서버에 보내지 않고 음수 ID를 준다', () async {
    final feedId = await repository.create(990100, _draft, bands: _bands);
    expect(feedId, isNegative);
    expect(server.requests, isEmpty);
    expect((await repository.fetchFeed(990100)).single.author.nickname, '나');
  });

  test('수정·삭제는 서버에 보낸 뒤 목록에 반영한다', () async {
    await repository.create(_concertId, _draft, bands: _bands);
    final post = (await repository.fetchFeed(_concertId)).single;

    await repository.update(
      post,
      _draft.copyWith(title: '새 제목', isNotice: true),
      bands: _bands,
    );
    expect(server.requests.last.method, 'PUT');
    expect(server.requests.last.path, '/api/v1/feeds/11');
    final updated = (await repository.fetchFeed(_concertId)).single;
    expect(updated.title, '새 제목');
    expect(updated.isNotice, isTrue);

    await repository.delete(updated);
    expect(server.requests.last.method, 'DELETE');
    expect(await repository.fetchFeed(_concertId), isEmpty);
  });

  test('하트는 서버가 센 수를 담는다', () async {
    server.responses['PUT /api/v1/feeds/11/reaction'] = (
      200,
      {
        'data': {'reactionCount': 4},
      },
    );
    await repository.create(_concertId, _draft, bands: _bands);
    final post = (await repository.fetchFeed(_concertId)).single;

    final reacted = await repository.setReaction(post, reacted: true);

    expect(reacted.reacted, isTrue);
    expect(reacted.reactionCount, 4);
    expect((await repository.fetchFeed(_concertId)).single.reactionCount, 4);
  });

  test('댓글을 달고 지우면 글의 댓글 수가 바뀐다', () async {
    server.responses
      ..['POST /api/v1/feeds/11/comments'] = (
        201,
        {
          'data': {'commentId': 3},
        },
      )
      ..['GET /api/v1/feeds/11/comments'] = (
        200,
        {
          'data': {
            'content': [
              {
                'commentId': 3,
                'body': '확인했습니다!',
                'author': {'userId': 2, 'nickname': '코코'},
                'isMine': true,
                'createdAt': '2026-12-03T12:00:00',
              },
            ],
            'page': 1,
            'size': 20,
            'totalElements': 1,
            'totalPages': 1,
            'hasNext': false,
          },
        },
      );
    await repository.create(_concertId, _draft, bands: _bands);

    expect(await repository.createComment(11, ' 확인했습니다! '), 3);
    expect(server.requests.last.body, {'body': '확인했습니다!'});
    expect((await repository.fetchFeed(_concertId)).single.commentCount, 1);

    final page = await repository.fetchComments(11, page: 1);
    expect(server.requests.last.query, 'page=1&size=20');
    expect(page.comments.single.author.nickname, '코코');
    expect(page.comments.single.isMine, isTrue);
    expect(page.hasNext, isFalse);

    await repository.deleteComment(11, 3);
    expect(server.requests.last.path, '/api/v1/feeds/11/comments/3');
    expect((await repository.fetchFeed(_concertId)).single.commentCount, 0);
  });

  group('서버 오류를 실패 이유로 바꾼다', () {
    Future<FeedFailure> failureFor(int status, Object body) async {
      server.responses['POST /api/v1/concerts/$_concertId/feeds'] = (
        status,
        body,
      );
      try {
        await repository.create(_concertId, _draft, bands: _bands);
      } on FeedFailure catch (failure) {
        return failure;
      }
      fail('실패해야 한다');
    }

    test('COMMON_004는 입력칸별 서버 문구를 담는다', () async {
      final failure = await failureFor(400, {
        'code': 'COMMON_004',
        'errors': [
          {'field': 'title', 'reason': '100자 이하'},
          {'field': 'bandIds', 'reason': '팀을 골라 주세요'},
        ],
      });
      expect(failure.reason, FeedFailureReason.invalid);
      expect(failure.serverReasons, {
        FeedPostField.title: '100자 이하',
        FeedPostField.bands: '팀을 골라 주세요',
      });
    });

    test('코드별 이유', () async {
      expect(
        (await failureFor(403, {'code': 'AUTH_005'})).reason,
        FeedFailureReason.forbidden,
      );
      expect(
        (await failureFor(404, {'code': 'CONCERT_001'})).reason,
        FeedFailureReason.concertMissing,
      );
      expect(
        (await failureFor(500, {'code': 'COMMON_001'})).reason,
        FeedFailureReason.failed,
      );
    });

    test('실패하면 목록에 넣지 않는다', () async {
      await failureFor(500, {'code': 'COMMON_001'});
      expect(await repository.fetchFeed(_concertId), isEmpty);
    });
  });

  test('예시 글은 서버에 보내지 않고 하트를 1인 1회로 센다', () async {
    final seeded = SessionFeedRepository(
      FeedService(Dio(BaseOptions(baseUrl: server.baseUrl))),
      seedSamples: true,
    );
    addTearDown(seeded.close);
    final posts = await seeded.fetchFeed(_concertId);
    expect(posts, isNotEmpty);
    expect(posts.every((post) => post.feedId < 0 && !post.isMine), isTrue);

    final first = posts.first;
    final once = await seeded.setReaction(first, reacted: true);
    final twice = await seeded.setReaction(once, reacted: true);
    expect(twice.reactionCount, first.reactionCount + 1);
    expect(server.requests, isEmpty);
  });

  test('로그아웃 뒤에 도착한 글쓰기 응답은 다음 계정의 피드에 들어가지 않는다', () async {
    server.gate = Completer();
    final changes = <int>[];
    repository.changes.listen(changes.add);

    final create = repository.create(_concertId, _draft, bands: _bands);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    // 세션이 끝나 이 저장소를 버린다 (ConcertSessionScope가 새 저장소를 만든다).
    repository.close();
    final next = SessionFeedRepository(
      FeedService(Dio(BaseOptions(baseUrl: server.baseUrl))),
    );
    addTearDown(next.close);

    server.gate!.complete();
    // 늦은 응답은 오류 없이 끝나고, 닫힌 저장소는 변경을 알리지 않는다.
    await create;
    await Future<void>.delayed(Duration.zero);
    expect(changes, isEmpty);
    expect(await next.fetchFeed(_concertId), isEmpty);
  });
}
