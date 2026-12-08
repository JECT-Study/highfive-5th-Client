import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/feeds/data/repositories/feed_repository.dart';
import 'package:highfive/features/feeds/data/services/feed_service.dart';
import 'package:highfive/features/feeds/models/feed_comment.dart';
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
const _draft = FeedPostDraft(title: '  리허설 공지  ', body: ' 토요일 3시 ');

const _author = {'userId': 3, 'nickname': '조하은', 'profileImageUrl': ''};

const _bandsJson = [
  {'bandId': 7, 'bandName': '소음공장'},
];

const _listItem = {
  'feedId': 11,
  'isNotice': false,
  'visibility': 'TEAM',
  'title': '셋리스트',
  'bodyPreview': '본문 앞부분',
  'thumbnailUrl': 'https://img/1',
  'author': _author,
  'bands': _bandsJson,
  'commentCount': 2,
  'reactionCount': 5,
  'isReacted': true,
  'isMine': false,
  'createdAt': '2026-12-08T10:00:00',
};

const _detail = {
  'feedId': 11,
  'isNotice': false,
  'visibility': 'ALL',
  'title': '리허설 순서 확정',
  'body': '10.11(일) 14:00 합주실 A룸',
  'images': [
    {'fileKey': 'k1', 'url': 'https://img/1'},
    {'fileKey': 'k2', 'url': 'https://img/2'},
  ],
  'attachments': [
    {
      'fileKey': 'f1',
      'fileName': '셋리스트.pdf',
      'url': 'https://file/1',
      'sizeBytes': 10,
    },
  ],
  'linkUrls': ['https://youtu.be/x'],
  'author': _author,
  'bands': _bandsJson,
  'reactionCount': 5,
  'isReacted': false,
  'isMine': true,
  'createdAt': '2026-12-08T10:00:00Z',
  'updatedAt': '2026-12-08T10:00:00Z',
};

FeedPost _post() => FeedPost(
  feedId: 11,
  concertId: _concertId,
  author: const FeedAuthor(nickname: '조하은'),
  isMine: true,
  isNotice: false,
  visibility: FeedVisibility.all,
  bands: const [],
  title: '',
  body: '본문',
  createdAt: DateTime.utc(2026, 12, 8),
);

Map<String, Object?> _page(List<Object?> content, {bool hasNext = false}) => {
  'data': {
    'content': content,
    'page': 1,
    'size': 20,
    'totalElements': content.length,
    'totalPages': 1,
    'hasNext': hasNext,
  },
};

void main() {
  late _LocalServer server;
  late RemoteFeedRepository repository;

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
    repository = RemoteFeedRepository(FeedService(dio));
  });

  test('글 목록은 칩·정렬·페이지를 보내고 목록 모양으로 옮긴다', () async {
    server.responses['GET /api/v1/concerts/$_concertId/feeds'] = (
      200,
      _page([_listItem], hasNext: true),
    );

    final page = await repository.fetchFeed(
      _concertId,
      scope: FeedScope.team,
      sort: FeedSort.oldest,
      page: 2,
    );

    expect(
      server.requests.single.query,
      'scope=TEAM&sort=OLDEST&page=2&size=20',
    );
    expect(page.hasNext, isTrue);
    final post = page.items.single;
    expect(post.feedId, 11);
    expect(post.concertId, _concertId);
    expect(post.isDetail, isFalse);
    expect(post.visibility, FeedVisibility.team);
    expect(post.body, '본문 앞부분');
    expect(post.thumbnailUrl, 'https://img/1');
    expect(post.bands.single.name, '소음공장');
    expect(post.author.nickname, '조하은');
    expect(post.author.profileImageUrl, isNull);
    expect((post.commentCount, post.reactionCount, post.reacted), (2, 5, true));
    // 시간대가 없는 서버 시각은 한국 시각이다.
    expect(post.createdAt, DateTime.utc(2026, 12, 8, 1));
  });

  test('공지 목록은 제목만 있는 공지로 옮긴다', () async {
    server.responses['GET /api/v1/concerts/$_concertId/feeds/notices'] = (
      200,
      _page([
        {
          'feedId': 3,
          'visibility': 'ALL',
          'title': '리허설 순서',
          'author': _author,
          'bands': _bandsJson,
          'createdAt': '2026-12-08T10:00:00',
        },
      ], hasNext: true),
    );

    final page = await repository.fetchNotices(
      _concertId,
      scope: FeedScope.all,
      page: 1,
      size: 2,
    );

    expect(server.requests.single.query, 'scope=ALL&page=1&size=2');
    expect(page.hasNext, isTrue);
    expect(page.items.single.isNotice, isTrue);
    expect(page.items.single.headline, '리허설 순서');
  });

  test('글 상세는 본문 전체와 사진·파일·링크를 담는다', () async {
    server.responses['GET /api/v1/feeds/11'] = (200, {'data': _detail});

    final post = await repository.fetchPost(_concertId, 11);

    expect(post.isDetail, isTrue);
    expect(post.isMine, isTrue);
    expect(post.body, '10.11(일) 14:00 합주실 A룸');
    expect([for (final image in post.images) image.fileKey], ['k1', 'k2']);
    expect(post.thumbnailUrl, 'https://img/1');
    expect(post.attachments.single.fileName, '셋리스트.pdf');
    expect(post.linkUrls, ['https://youtu.be/x']);
    expect(post.createdAt, DateTime.utc(2026, 12, 8, 10));
  });

  test('글을 쓰면 다듬은 값과 남길 사진·파일 키를 보내고 변경을 알린다', () async {
    server.responses['POST /api/v1/concerts/$_concertId/feeds'] = (
      201,
      {
        'data': {'feedId': 11},
      },
    );
    final changes = <FeedChange>[];
    repository.changes.listen(changes.add);

    final feedId = await repository.create(
      _concertId,
      _draft.copyWith(
        visibility: FeedVisibility.team,
        bandIds: {9, 7},
        images: const [FeedImage(fileKey: 'k1', url: 'https://img/1')],
        attachments: const [
          FeedAttachment(fileKey: 'f1', fileName: '셋리스트.pdf'),
        ],
        linkUrls: [' https://youtu.be/x '],
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(feedId, 11);
    expect(server.requests.single.body, {
      'isNotice': false,
      'visibility': 'TEAM',
      'bandIds': [7, 9],
      'title': '리허설 공지',
      'body': '토요일 3시',
      'imageFileKeys': ['k1'],
      'attachments': [
        {'fileKey': 'f1', 'fileName': '셋리스트.pdf'},
      ],
      'linkUrls': ['https://youtu.be/x'],
    });
    expect(changes.single, isA<FeedPostsChanged>());
    expect(changes.single.concertId, _concertId);
  });

  test('전체 공개 글은 밴드 ID를 보내지 않는다', () async {
    server.responses['POST /api/v1/concerts/$_concertId/feeds'] = (
      201,
      {
        'data': {'feedId': 11},
      },
    );
    await repository.create(_concertId, _draft.copyWith(bandIds: {7}));
    expect(
      (server.requests.single.body! as Map).containsKey('bandIds'),
      isFalse,
    );
  });

  test('목록 글을 공지로 올리면 상세를 읽어 나머지 값을 그대로 보낸다', () async {
    server.responses
      ..['GET /api/v1/concerts/$_concertId/feeds'] = (200, _page([_listItem]))
      ..['GET /api/v1/feeds/11'] = (200, {'data': _detail});
    final changes = <FeedChange>[];
    repository.changes.listen(changes.add);
    final listed = (await repository.fetchFeed(
      _concertId,
      scope: FeedScope.all,
      sort: FeedSort.latest,
      page: 1,
    )).items.single;

    await repository.setNotice(listed, notice: true);
    await Future<void>.delayed(Duration.zero);

    expect(
      [for (final request in server.requests) request.method],
      ['GET', 'GET', 'PUT'],
    );
    final put = server.requests.last;
    expect(put.path, '/api/v1/feeds/11');
    expect(put.body, {
      'isNotice': true,
      'visibility': 'ALL',
      'title': '리허설 순서 확정',
      'body': '10.11(일) 14:00 합주실 A룸',
      'imageFileKeys': ['k1', 'k2'],
      'attachments': [
        {'fileKey': 'f1', 'fileName': '셋리스트.pdf'},
      ],
      'linkUrls': ['https://youtu.be/x'],
    });
    expect((changes.single as FeedPostsChanged).feedId, 11);
  });

  test('삭제·하트를 보내고, 하트는 서버가 센 수를 돌려준다', () async {
    server.responses['PUT /api/v1/feeds/11/reaction'] = (
      200,
      {
        'data': {'reactionCount': 6},
      },
    );
    final post = _post();

    expect(await repository.setReaction(post, reacted: true), 6);
    await repository.delete(post);

    expect(
      [
        for (final request in server.requests)
          '${request.method} ${request.path}',
      ],
      ['PUT /api/v1/feeds/11/reaction', 'DELETE /api/v1/feeds/11'],
    );
  });

  test('댓글을 읽고 달고 지우며, 댓글 수 변경을 알린다', () async {
    server.responses
      ..['GET /api/v1/feeds/11/comments'] = (
        200,
        _page([
          {
            'commentId': 1,
            'body': '시간 맞춰 갈게요.',
            'author': {
              'userId': 4,
              'nickname': '탈퇴한 사용자',
              'profileImageUrl': null,
            },
            'isMine': false,
            'createdAt': '2026-12-08T10:00:00',
          },
        ]),
      )
      ..['POST /api/v1/feeds/11/comments'] = (
        201,
        {
          'data': {'commentId': 2},
        },
      );
    final changes = <FeedChange>[];
    repository.changes.listen(changes.add);
    final post = _post();

    final page = await repository.fetchComments(11, page: 1);
    final commentId = await repository.createComment(post, '  확인했어요  ');
    await repository.deleteComment(post, commentId);
    await Future<void>.delayed(Duration.zero);

    expect(server.requests.first.query, 'page=1&size=100');
    final FeedComment comment = page.items.single;
    expect(comment.author.nickname, '탈퇴한 사용자');
    expect(page.totalCount, 1);
    expect(server.requests[1].body, {'body': '확인했어요'});
    expect(server.requests.last.path, '/api/v1/feeds/11/comments/2');
    expect(
      [
        for (final change in changes.cast<FeedCommentsChanged>())
          (change.feedId, change.delta),
      ],
      [(11, 1), (11, -1)],
    );
  });

  group('실패', () {
    Future<FeedFailure> failureFor(int status, Object body) async {
      server.responses['POST /api/v1/concerts/$_concertId/feeds'] = (
        status,
        body,
      );
      try {
        await repository.create(_concertId, _draft);
      } on FeedFailure catch (failure) {
        return failure;
      }
      fail('실패해야 한다');
    }

    test('COMMON_004는 입력칸별 서버 문구를 담는다 (금지어도 같은 자리에)', () async {
      final failure = await failureFor(400, {
        'code': 'COMMON_004',
        'errors': [
          {'field': 'title', 'reason': '100자 이하'},
          {'field': 'body', 'reason': '사용할 수 없는 단어가 포함돼 있어요'},
          {'field': 'bandIds', 'reason': '팀을 골라 주세요'},
          {'field': 'attachments[0].fileName', 'reason': '이름이 없어요'},
        ],
      });
      expect(failure.reason, FeedFailureReason.invalid);
      expect(failure.serverReasons, {
        FeedPostField.title: '100자 이하',
        FeedPostField.body: '사용할 수 없는 단어가 포함돼 있어요',
        FeedPostField.bands: '팀을 골라 주세요',
        FeedPostField.files: '이름이 없어요',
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
        (await failureFor(404, {'code': 'CONCERT_004'})).reason,
        FeedFailureReason.postMissing,
      );
      expect(
        (await failureFor(500, {'code': 'COMMON_001'})).reason,
        FeedFailureReason.failed,
      );
    });

    test('실패하면 변경을 알리지 않는다', () async {
      final changes = <FeedChange>[];
      repository.changes.listen(changes.add);
      await failureFor(500, {'code': 'COMMON_001'});
      await Future<void>.delayed(Duration.zero);
      expect(changes, isEmpty);
    });
  });
}
