import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/lineup/data/repositories/lineup_repository.dart';
import 'package:highfive/features/lineup/data/repositories/network_lineup_repository.dart';
import 'package:highfive/features/lineup/data/services/lineup_service.dart';
import 'package:highfive/features/lineup/models/lineup.dart';

class _Adapter implements HttpClientAdapter {
  int status = 200;
  Object? data = <String, Object?>{};
  String code = 'COMMON_000';
  late RequestOptions request;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    return ResponseBody.fromString(
      jsonEncode({'status': status, 'code': code, 'message': '', 'data': data}),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _band = {
  'bandId': 3,
  'name': '소음공장',
  'profileImageUrl': null,
  'genres': ['ROCK', 'INDIE'],
  'memberCount': 4,
};

void main() {
  late _Adapter adapter;
  late LineupRepository repository;
  late Dio dio;
  setUp(() {
    adapter = _Adapter();
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter;
    repository = NetworkLineupRepository(LineupService(dio));
  });
  tearDown(() => dio.close(force: true));

  test('라인업 응답의 팀·밴드·미리보기 필드를 모델로 변환한다', () async {
    adapter.data = {
      'teams': [
        {
          'concertTeamId': 21,
          'lineupOrder': 2,
          'isHost': true,
          'band': _band,
          'setlistPreview': ['Creep', '한숨', '나는 나비'],
          'setlistTotalCount': 5,
        },
      ],
      'emptySlotCount': 2,
    };
    final lineup = await repository.getLineup(1);
    expect(adapter.request.method, 'GET');
    expect(
      adapter.request.uri.toString(),
      'https://api.test/api/v1/concerts/1/lineup',
    );
    expect(
      lineup,
      const Lineup(
        teams: [
          LineupTeam(
            concertTeamId: 21,
            lineupOrder: 2,
            isHost: true,
            band: LineupBand(
              bandId: 3,
              name: '소음공장',
              genres: ['ROCK', 'INDIE'],
              memberCount: 4,
            ),
            setlistPreview: ['Creep', '한숨', '나는 나비'],
            setlistTotalCount: 5,
          ),
        ],
        emptySlotCount: 2,
      ),
    );
  });

  test('공연 순서가 미정인 팀도 서버 배열 위치와 미리보기를 유지한다', () async {
    Map<String, Object?> team(int id, int? order, String? customGenre) => {
      'concertTeamId': id,
      'lineupOrder': order,
      'isHost': false,
      'band': {
        ..._band,
        'bandId': id,
        'genres': ['ROCK', 'ETC'],
        'genreCustomName': customGenre,
      },
      'setlistPreview': ['미리보기'],
      'setlistTotalCount': 4,
    };
    adapter.data = {
      'teams': [team(11, null, '슈게이즈'), team(22, 2, null)],
      'emptySlotCount': 1,
    };
    final lineup = await repository.getLineup(84);
    expect(lineup.teams.map((team) => team.band.bandId), [11, 22]);
    expect(lineup.teams.map((team) => team.lineupOrder), [null, 2]);
    expect(lineup.teams.map((team) => team.band.genreCustomName), [
      '슈게이즈',
      null,
    ]);
    expect(lineup.teams.first.setlistTotalCount, 4);
    expect(lineup.emptySlotCount, 1);
  });

  test('서버 성공 코드가 아닌 응답을 정상 라인업으로 표시하지 않는다', () async {
    adapter.code = 'COMMON_005';
    adapter.data = {'teams': [], 'emptySlotCount': 0};
    await expectLater(
      repository.getLineup(84),
      throwsA(isA<UnknownApiException>()),
    );
  });

  test('실공연에서 라인업 순서 변경을 지원한다', () {
    expect(repository.supportsEditing(84), isTrue);
    expect(repository.supportsEditing(84, bandId: 3), isTrue);
    expect(repository.supportsEditing(84, bandId: 0), isFalse);
    expect(repository.supportsEditing(0), isFalse);
  });

  test('라인업 변경은 bandIds 전체를 PUT으로 전송한다', () async {
    await repository.saveLineup(2, [7, 3, 12]);
    expect(adapter.request.method, 'PUT');
    expect(adapter.request.path, '/api/v1/concerts/2/lineup');
    expect(adapter.request.followRedirects, isFalse);
    expect(adapter.request.data, {
      'bandIds': [7, 3, 12],
    });
  });

  for (final (status, code, data) in [
    (202, 'COMMON_000', <String, Object?>{}),
    (200, 'COMMON_005', <String, Object?>{}),
    (200, 'COMMON_000', null),
  ]) {
    test('라인업 저장 응답의 HTTP $status · $code · data $data 조합을 거부한다', () async {
      adapter.status = status;
      adapter.code = code;
      adapter.data = data;
      await expectLater(
        repository.saveLineup(2, [7, 3, 12]),
        throwsA(isA<UnknownApiException>()),
      );
    });
  }

  test('성공 계약과 다른 셋리스트 응답은 조회·저장 성공으로 인정하지 않는다', () async {
    adapter.status = 202;
    await expectLater(
      repository.saveSetlist(2, 3, []),
      throwsA(isA<UnknownApiException>()),
    );
    adapter.status = 200;
    adapter.data = {
      'band': _band,
      'songs': [],
      'isHost': true,
      'canEdit': true,
    };
    adapter.code = 'COMMON_005';
    await expectLater(
      repository.getSetlist(2, 3),
      throwsA(isA<UnknownApiException>()),
    );
  });

  test('셋리스트 응답에서 자작곡 nullable 필드와 검색 곡 재생 링크를 유지한다', () async {
    adapter.data = {
      'isHost': false,
      'canEdit': false,
      'band': _band,
      'songs': [
        {'type': 'ORIGINAL', 'songTitle': '새벽의 노래'},
        {
          'type': 'SEARCHED',
          'trackId': 'abc123',
          'songTitle': 'Wonderwall',
          'artist': 'Oasis',
          'durationSeconds': 258,
          'albumImageUrl': 'https://image.test/album',
          'externalUrl': 'https://music.test/abc123',
        },
      ],
    };
    final setlist = await repository.getSetlist(2, 3);
    expect(adapter.request.path, '/api/v1/concerts/2/teams/3/setlist');
    expect(adapter.request.method, 'GET');
    expect(setlist.canEdit, isFalse);
    expect(setlist.isHost, isFalse);
    expect(setlist.songs, const [
      LineupSong(type: SongType.original, songTitle: '새벽의 노래'),
      LineupSong(
        type: SongType.searched,
        songTitle: 'Wonderwall',
        trackId: 'abc123',
        artist: 'Oasis',
        durationSeconds: 258,
        albumImageUrl: 'https://image.test/album',
        externalUrl: 'https://music.test/abc123',
      ),
    ]);
  });

  test('곡 저장은 순서·중복을 유지하며 자작곡 검색 필드와 externalUrl을 제외한다', () async {
    const searched = LineupSong(
      type: SongType.searched,
      trackId: 'abc123',
      songTitle: 'Wonderwall',
      artist: 'Oasis',
      durationSeconds: 258,
      albumImageUrl: 'https://image.test/album',
      externalUrl: 'https://music.test/abc123',
    );
    await repository.saveSetlist(1, 3, [
      const LineupSong(type: SongType.original, songTitle: '자작곡'),
      const LineupSong(
        type: SongType.original,
        songTitle: '시간 있는 곡',
        artist: '작성한 이름',
        durationSeconds: 12,
      ),
      searched,
      searched,
    ]);
    expect(adapter.request.method, 'PUT');
    expect(adapter.request.path, '/api/v1/concerts/1/teams/3/setlist');
    const searchedJson = {
      'type': 'SEARCHED',
      'trackId': 'abc123',
      'songTitle': 'Wonderwall',
      'artist': 'Oasis',
      'durationSeconds': 258,
      'albumImageUrl': 'https://image.test/album',
    };
    expect(adapter.request.data, {
      'songs': [
        {'type': 'ORIGINAL', 'songTitle': '자작곡'},
        {
          'type': 'ORIGINAL',
          'songTitle': '시간 있는 곡',
          'artist': '작성한 이름',
          'durationSeconds': 12,
        },
        searchedJson,
        searchedJson,
      ],
    });
  });

  test('직접 입력한 일반 곡을 서버용 검색 곡이나 자작곡으로 바꾸지 않는다', () async {
    const manual = LineupSong(
      type: SongType.manual,
      songTitle: '앵콜',
      artist: '다른 팀',
    );
    await expectLater(
      repository.saveSetlist(1, 3, [manual]),
      throwsUnsupportedError,
    );
  });

  test('빈 곡 배열로 셋리스트를 비운다', () async {
    await repository.saveSetlist(1, 3, []);
    expect(adapter.request.data, {'songs': <Object>[]});
  });

  test('검색은 keyword를 인코딩하고 type 없는 결과를 searched로 변환한다', () async {
    adapter.data = {
      'songs': [
        {
          'trackId': 'abc123',
          'songTitle': 'Wonderwall',
          'artist': 'Oasis',
          'durationSeconds': 258,
          'albumImageUrl': null,
        },
      ],
    };
    final songs = await repository.searchSongs(1, ' Oasis & rock ');
    expect(adapter.request.method, 'GET');
    expect(adapter.request.uri.path, '/api/v1/songs');
    expect(adapter.request.uri.queryParameters, {'keyword': 'Oasis & rock'});
    expect(songs, const [
      LineupSong(
        type: SongType.searched,
        trackId: 'abc123',
        songTitle: 'Wonderwall',
        artist: 'Oasis',
        durationSeconds: 258,
      ),
    ]);
  });

  test('검색 결과가 없으면 빈 배열이다', () async {
    adapter.data = {'songs': <Object>[]};
    expect(await repository.searchSongs(1, 'none'), isEmpty);
  });

  for (final (status, code) in [
    (400, 'COMMON_004'),
    (403, 'AUTH_005'),
    (404, 'CONCERT_001'),
    (404, 'CONCERT_007'),
    (409, 'CONCERT_014'),
    (409, 'CONCERT_016'),
    (503, 'CONCERT_013'),
  ]) {
    test('HTTP $status $code 오류를 모든 저장소 진입점에서 보존한다', () async {
      adapter.status = status;
      adapter.code = code;
      for (final operation in [
        () => repository.getLineup(1),
        () => repository.saveLineup(1, [3, 7, 12]),
        () => repository.getSetlist(1, 3),
        () => repository.saveSetlist(1, 3, []),
        () => repository.searchSongs(1, 'Oasis'),
      ]) {
        await expectLater(
          operation(),
          throwsA(
            isA<ApiException>()
                .having((error) => error.statusCode, 'statusCode', status)
                .having((error) => error.code, 'code', code),
          ),
        );
      }
    });
  }
}
