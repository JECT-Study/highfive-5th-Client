import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/performances/data/repositories/my_concerts_repository.dart';
import 'package:highfive/features/performances/data/services/my_concerts_service.dart';
import 'package:highfive/features/performances/models/concert_status.dart';

import '../../../../helpers/concert_http_adapter.dart';

Map<String, Object?> _concert(int id, {String? place, String? region}) => {
  'concertId': id,
  'title': '공연 $id',
  'status': 'PREPARING',
  'isHost': false,
  'place': place,
  'region': region,
};

void main() {
  late Dio dio;
  late RemoteMyConcertsRepository repository;

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'https://concert.test'));
    repository = RemoteMyConcertsRepository(
      MyConcertsService(dio),
      loadRegionNames: () async => fail('지역 코드 조회가 필요하지 않은 목록입니다.'),
    );
  });
  tearDown(() => dio.close(force: true));

  test('진행 중인 날짜 미정 공연에 내 밴드 두 팀이 참여해도 카드 한 장을 반환한다', () async {
    final adapter = ConcertHttpAdapter(
      (_) => concertResponse({
        'page': 1,
        'hasNext': true,
        'content': [
          {
            'concertId': 43,
            'title': '두 밴드의 합동 공연',
            'performDate': null,
            'startTime': null,
            'place': null,
            'posterImageUrl': null,
            'isHost': true,
            'status': 'PREPARING',
            'myBands': [
              {'bandId': 2, 'name': '우리 팀'},
              {'bandId': 3, 'name': '다른 소속 팀'},
            ],
          },
        ],
      }),
    );
    dio.httpClientAdapter = adapter;

    final result = await repository.fetchPage(MyConcertType.ongoing, page: 1);

    final request = adapter.requests.single;
    expect(request.method, 'GET');
    expect(request.path, '/api/v1/users/me/concerts');
    expect(request.queryParameters, {'type': 'ONGOING', 'page': 1, 'size': 10});
    expect(result.hasNext, isTrue);
    final concert = result.items.single;
    expect(concert.concertId, 43);
    expect(concert.title, '두 밴드의 합동 공연');
    expect(concert.isHost, isTrue);
    expect(concert.status, ConcertStatus.preparing);
    expect([
      concert.performDate,
      concert.startTime,
      concert.area,
      concert.posterImageUrl,
    ], everyElement(isNull));
  });

  test('지난 공연의 별도 페이지에서 종료 상태와 장소·날짜를 그대로 읽는다', () async {
    final adapter = ConcertHttpAdapter(
      (_) => concertResponse({
        'page': 2,
        'hasNext': false,
        'content': [
          {
            'concertId': 11,
            'title': '지난 공연',
            'performDate': '2026-12-02',
            'startTime': '19:30:00',
            'place': '마포 라이브홀',
            'posterImageUrl': 'https://images.example/poster.png',
            'isHost': false,
            'status': 'ENDED',
            'myBands': [
              {'bandId': 7, 'name': '참가 팀'},
            ],
          },
        ],
      }),
    );
    dio.httpClientAdapter = adapter;

    final result = await repository.fetchPage(MyConcertType.past, page: 2);

    expect(adapter.requests.single.queryParameters, {
      'type': 'PAST',
      'page': 2,
      'size': 10,
    });
    expect(result.hasNext, isFalse);
    final concert = result.items.single;
    expect(concert.concertId, 11);
    expect(concert.status, ConcertStatus.ended);
    expect(concert.isHost, isFalse);
    expect(concert.performDate, '2026-12-02');
    expect(concert.startTime, '19:30:00');
    expect(concert.area, '마포 라이브홀');
    expect(concert.posterImageUrl, 'https://images.example/poster.png');
  });

  test('공연장 또는 지역 이름이 있는 목록은 지역 코드를 조회하지 않는다', () async {
    var lookups = 0;
    repository = RemoteMyConcertsRepository(
      MyConcertsService(dio),
      loadRegionNames: () async {
        lookups++;
        return {'SEOUL': '서울'};
      },
    );
    dio.httpClientAdapter = ConcertHttpAdapter(
      (_) => concertResponse({
        'page': 1,
        'hasNext': false,
        'content': [
          _concert(1, place: '  마포 라이브홀 ', region: 'SEOUL'),
          _concert(2, place: ' ', region: ' 서울 마포구 '),
          _concert(3, region: ' '),
        ],
      }),
    );

    final page = await repository.fetchPage(MyConcertType.ongoing, page: 1);
    expect(page.items.map((item) => item.area), ['마포 라이브홀', '서울 마포구', null]);
    expect(lookups, 0);
  });

  test('한 페이지의 지역 코드는 한 번만 조회하고 없는 코드는 장소 미정으로 둔다', () async {
    var lookups = 0;
    repository = RemoteMyConcertsRepository(
      MyConcertsService(dio),
      loadRegionNames: () async {
        lookups++;
        return {'SEOUL': '서울', 'BUSAN': '부산'};
      },
    );
    dio.httpClientAdapter = ConcertHttpAdapter(
      (_) => concertResponse({
        'page': 1,
        'hasNext': true,
        'content': [
          _concert(1, region: 'SEOUL'),
          _concert(2, place: ' ', region: ' BUSAN '),
          _concert(3, region: 'NEW_REGION'),
        ],
      }),
    );

    final page = await repository.fetchPage(MyConcertType.ongoing, page: 1);
    expect(page.items.map((item) => item.area), ['서울', '부산', null]);
    expect(page.hasNext, isTrue);
    expect(lookups, 1);
  });

  test('지역 코드 조회가 실패해도 공연과 서버의 다음 페이지 정보는 유지한다', () async {
    repository = RemoteMyConcertsRepository(
      MyConcertsService(dio),
      loadRegionNames: () async => throw const NetworkException(),
    );
    dio.httpClientAdapter = ConcertHttpAdapter(
      (_) => concertResponse({
        'page': 1,
        'hasNext': true,
        'content': [_concert(1, region: 'SEOUL'), _concert(2, region: '부산')],
      }),
    );

    final page = await repository.fetchPage(MyConcertType.ongoing, page: 1);
    expect(page.items.map((item) => item.area), [null, '부산']);
    expect(page.hasNext, isTrue);
  });

  test('hasNext가 없거나 요청한 페이지와 다르면 빈 목록으로 처리하지 않는다', () async {
    for (final data in [
      {'content': [], 'page': 1},
      {'content': [], 'page': 2, 'hasNext': false},
    ]) {
      dio.httpClientAdapter = ConcertHttpAdapter((_) => concertResponse(data));
      await expectLater(
        repository.fetchPage(MyConcertType.past, page: 1),
        throwsA(isA<UnknownApiException>()),
      );
    }
  });

  test('인증 실패가 빈 공연 이력으로 보이지 않도록 서버 오류를 전달한다', () async {
    dio.httpClientAdapter = ConcertHttpAdapter(
      (_) => concertResponse(null, status: 401, code: 'AUTH_006'),
    );
    await expectLater(
      repository.fetchPage(MyConcertType.past, page: 1),
      throwsA(
        isA<ApiException>().having((error) => error.statusCode, 'status', 401),
      ),
    );
  });
}
