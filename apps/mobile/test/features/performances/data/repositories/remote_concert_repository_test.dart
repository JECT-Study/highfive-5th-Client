import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/performances/data/repositories/concert_repository.dart';
import 'package:highfive/features/performances/data/services/concert_detail_service.dart';
import 'package:highfive/features/performances/models/concert_status.dart';

import '../../../../helpers/concert_http_adapter.dart';

void main() {
  late ConcertHttpAdapter adapter;
  late Dio dio;
  late RemoteConcertRepository repository;

  setUp(() {
    adapter = ConcertHttpAdapter((_) => concertResponse(concertData()));
    dio = Dio(BaseOptions(baseUrl: 'https://concert.test'))
      ..httpClientAdapter = adapter;
    repository = RemoteConcertRepository(ConcertDetailService(dio));
  });
  tearDown(() => dio.close(force: true));

  test('실제 GET 경로의 data를 읽고 null·숨은 필드·version·권한을 보존한다', () async {
    final detail = await repository.fetchDetail(84);

    expect(adapter.requests.single.method, 'GET');
    expect(adapter.requests.single.path, '/api/v1/concerts/84');
    expect(adapter.bodies.single, isNull);
    expect(detail.concertId, 84);
    expect(detail.title, '공연 원본');
    expect(detail.genres, ['ROCK', 'INDIE']);
    expect(detail.recruitTeamCount, 4);
    expect([
      detail.performDate,
      detail.startTime,
      detail.endTime,
      detail.place,
      detail.address,
      detail.rentalFee,
      detail.recruitment,
    ], everyElement(isNull));
    expect(detail.region, 'SEOUL');
    expect(detail.posterImageUrl, 'https://images.example/poster.png');
    expect(detail.version, 17);
    expect(detail.updatedAt, '2026-11-29T14:02:00');
    expect(detail.hostBandId, 9);
    expect(detail.myBandIds, [9, 21]);
    expect(detail.myPermissions.isHostLeader, isFalse);
    expect(detail.myPermissions.isTeamLeader, isTrue);
  });

  test('지역과 포스터가 없는 GET도 null 그대로 반환한다', () async {
    final data = concertData()
      ..['region'] = null
      ..['posterImageUrl'] = null;
    adapter = ConcertHttpAdapter((_) => concertResponse(data));
    dio.httpClientAdapter = adapter;

    final detail = await repository.fetchDetail(84);

    expect(detail.region, isNull);
    expect(detail.posterImageUrl, isNull);
  });

  for (final entry in {
    'PREPARING': ConcertStatus.preparing,
    'SELLING': ConcertStatus.selling,
    'ENDED': ConcertStatus.ended,
  }.entries) {
    test('Swagger ${entry.key} 상태를 실제 GET에서 해석한다', () async {
      adapter = ConcertHttpAdapter(
        (_) => concertResponse(concertData(status: entry.key)),
      );
      dio.httpClientAdapter = adapter;

      final detail = await repository.fetchDetail(84);

      expect(detail.status, entry.value);
      expect(detail.myPermissions.isHostLeader, isFalse);
      expect(detail.myPermissions.isTeamLeader, isTrue);
    });
  }

  for (final entry in {403: 'AUTH_005', 404: 'CONCERT_001'}.entries) {
    test('GET ${entry.key}의 HTTP 상태와 서버 오류 코드를 보존한다', () async {
      adapter = ConcertHttpAdapter(
        (_) => concertResponse(null, status: entry.key, code: entry.value),
      );
      dio.httpClientAdapter = adapter;

      await expectLater(
        repository.fetchDetail(84),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', entry.key)
              .having((e) => e.code, 'code', entry.value),
        ),
      );
      expect(adapter.requests, hasLength(1));
    });
  }

  for (final type in [
    DioExceptionType.connectionError,
    DioExceptionType.receiveTimeout,
  ]) {
    test('GET $type 전송 실패를 네트워크 오류로 반환한다', () async {
      adapter = ConcertHttpAdapter(
        (request) => throw DioException(requestOptions: request, type: type),
      );
      dio.httpClientAdapter = adapter;

      await expectLater(
        repository.fetchDetail(84),
        throwsA(isA<NetworkException>()),
      );
      expect(adapter.requests, hasLength(1));
    });
  }
}
