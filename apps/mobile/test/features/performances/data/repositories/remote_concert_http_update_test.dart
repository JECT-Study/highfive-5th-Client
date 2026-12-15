import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/performances/data/dto/concert_update_error_dto.dart';
import 'package:highfive/features/performances/data/repositories/concert_edit_repository.dart';
import 'package:highfive/features/performances/data/repositories/concert_repository.dart';
import 'package:highfive/features/performances/data/services/concert_detail_service.dart';
import 'package:highfive/features/performances/data/services/concert_edit_service.dart';
import 'package:highfive/features/performances/models/concert_edit_failure.dart';
import 'package:highfive/features/performances/models/concert_edit_form.dart';
import 'package:highfive/features/performances/models/concert_update.dart';

import '../../../../helpers/concert_http_adapter.dart';

const _update = ConcertUpdate(
  title: '수정 공연',
  genres: ['ROCK', 'INDIE'],
  recruitTeamCount: 4,
  performDate: null,
  startTime: null,
  endTime: null,
  place: null,
  address: null,
  region: 'SEOUL',
  rentalFee: null,
  posterImageUrl: 'https://images.example/poster.png',
  version: 17,
);

void main() {
  late ConcertHttpAdapter adapter;
  late Dio dio;
  late RemoteConcertEditRepository edits;

  setUp(() {
    adapter = ConcertHttpAdapter((_) => concertResponse({}));
    dio = Dio(BaseOptions(baseUrl: 'https://concert.test'))
      ..httpClientAdapter = adapter;
    edits = RemoteConcertEditRepository(ConcertEditService(dio));
  });
  tearDown(() => dio.close(force: true));

  for (final hiddenFieldsAreNull in [false, true]) {
    test('GET에서 폼을 거친 PUT은 null·숨은 필드·version을 왕복한다 '
        '(숨은 값 null: $hiddenFieldsAreNull)', () async {
      final data = concertData();
      if (hiddenFieldsAreNull) {
        data['region'] = null;
        data['posterImageUrl'] = null;
      } else {
        data['place'] = '롤링홀';
        data['address'] = '서울 마포구';
        data['latitude'] = 37.5484321;
        data['longitude'] = 126.9201568;
      }
      var reads = 0;
      adapter = ConcertHttpAdapter((request) {
        if (request.method == 'PUT') return concertResponse({});
        reads++;
        return concertResponse({
          ...data,
          if (reads > 1) 'title': '수정 공연',
          if (reads > 1) 'version': 18,
        });
      });
      dio.httpClientAdapter = adapter;
      final details = RemoteConcertRepository(ConcertDetailService(dio));
      final source = await details.fetchDetail(84);
      final form = ConcertEditForm(source)..title = '수정 공연';

      await edits.update(source.concertId, form.toUpdate());
      final refreshed = await details.fetchDetail(84);

      expect(adapter.requests.map((r) => r.method), ['GET', 'PUT', 'GET']);
      expect(
        adapter.requests.map((r) => r.path),
        List.filled(3, '/api/v1/concerts/84'),
      );
      expect(adapter.bodies[1], {
        'title': '수정 공연',
        'genres': ['ROCK', 'INDIE'],
        'genreCustomName': null,
        'recruitTeamCount': 4,
        'performDate': null,
        'startTime': null,
        'endTime': null,
        'place': hiddenFieldsAreNull ? null : '롤링홀',
        'address': hiddenFieldsAreNull ? null : '서울 마포구',
        'region': hiddenFieldsAreNull ? null : 'SEOUL',
        'latitude': hiddenFieldsAreNull ? null : 37.5484321,
        'longitude': hiddenFieldsAreNull ? null : 126.9201568,
        'rentalFee': null,
        'posterImageUrl': hiddenFieldsAreNull
            ? null
            : 'https://images.example/poster.png',
        'version': 17,
      });
      expect(refreshed.title, '수정 공연');
      expect(refreshed.coordinates, source.coordinates);
      expect(refreshed.version, 18);
      expect(ConcertUpdate.fromDetail(refreshed).version, 18);
    });
  }

  test('상세에서 기타 장르명만 변경한 PUT은 기존 장르와 version을 보존한다', () async {
    final source = {
      ...concertData(),
      'genres': ['INDIE', 'ETC'],
      'genreCustomName': '퓨전',
    };
    adapter = ConcertHttpAdapter(
      (request) => concertResponse(request.method == 'GET' ? source : {}),
    );
    dio.httpClientAdapter = adapter;
    final details = RemoteConcertRepository(ConcertDetailService(dio));
    final form = ConcertEditForm(await details.fetchDetail(84));
    expect(form.genreCustomName, '퓨전');
    form.genreCustomName = '  시티팝  ';
    await edits.update(84, form.toUpdate());
    final body = adapter.bodies.last! as Map<String, dynamic>;
    expect(body['genres'], ['INDIE', 'ETC']);
    expect(body['genreCustomName'], '시티팝');
    expect(body['version'], source['version']);
  });

  test('PUT은 확정된 날짜·자정 이후 시각·장소와 0원 대관비도 보존한다', () async {
    await edits.update(
      84,
      _update.copyWith(
        performDate: '2026-12-20',
        startTime: '23:30:15',
        endTime: '01:00:45',
        place: '공연장',
        address: '서울 마포구',
        rentalFee: 0,
      ),
    );

    expect(adapter.requests.single.method, 'PUT');
    expect(adapter.requests.single.path, '/api/v1/concerts/84');
    expect(adapter.bodies.single, {
      'title': '수정 공연',
      'genres': ['ROCK', 'INDIE'],
      'genreCustomName': null,
      'recruitTeamCount': 4,
      'performDate': '2026-12-20',
      'startTime': '23:30:15',
      'endTime': '01:00:45',
      'place': '공연장',
      'address': '서울 마포구',
      'region': 'SEOUL',
      'latitude': null,
      'longitude': null,
      'rentalFee': 0,
      'posterImageUrl': 'https://images.example/poster.png',
      'version': 17,
    });
  });

  for (final entry in [
    (403, 'AUTH_005', ConcertEditFailureReason.forbidden),
    (404, 'CONCERT_001', ConcertEditFailureReason.missing),
    (409, 'CONCERT_012', ConcertEditFailureReason.conflict),
  ]) {
    test('PUT ${entry.$1} ${entry.$2}는 원래 코드를 보존하고 자동 재전송하지 않는다', () async {
      adapter = ConcertHttpAdapter(
        (_) => concertResponse(null, status: entry.$1, code: entry.$2),
      );
      dio.httpClientAdapter = adapter;

      await expectLater(
        edits.update(84, _update),
        throwsA(
          isA<ConcertEditFailure>()
              .having((e) => e.reason, 'reason', entry.$3)
              .having(
                (e) => e.cause,
                'cause',
                isA<ConcertUpdateErrorDto>().having(
                  (e) => e.error,
                  'error',
                  isA<ApiException>()
                      .having((e) => e.statusCode, 'statusCode', entry.$1)
                      .having((e) => e.code, 'code', entry.$2),
                ),
              ),
        ),
      );
      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.method, 'PUT');
    });
  }

  for (final type in [
    DioExceptionType.connectionError,
    DioExceptionType.receiveTimeout,
  ]) {
    test('PUT $type 응답 유실은 결과 불명이며 자동 재전송하지 않는다', () async {
      adapter = ConcertHttpAdapter(
        (request) => throw DioException(requestOptions: request, type: type),
      );
      dio.httpClientAdapter = adapter;

      await expectLater(
        edits.update(84, _update),
        throwsA(
          isA<ConcertEditFailure>()
              .having(
                (e) => e.reason,
                'reason',
                ConcertEditFailureReason.unconfirmed,
              )
              .having(
                (e) => e.cause,
                'cause',
                isA<ConcertUpdateErrorDto>().having(
                  (e) => e.error,
                  'error',
                  isA<NetworkException>(),
                ),
              ),
        ),
      );
      expect(adapter.requests, hasLength(1));
      expect(adapter.bodies.single, isA<Map<String, dynamic>>());
    });
  }

  test('연결 전 시간 초과면 결과 재조회 잠금 없이 직접 재시도할 수 있다', () async {
    adapter = ConcertHttpAdapter(
      (request) => throw DioException(
        requestOptions: request,
        type: DioExceptionType.connectionTimeout,
      ),
    );
    dio.httpClientAdapter = adapter;
    await expectLater(
      edits.update(84, _update),
      throwsA(
        isA<ConcertEditFailure>().having(
          (e) => e.reason,
          'reason',
          ConcertEditFailureReason.failed,
        ),
      ),
    );
    expect(adapter.requests, hasLength(1));
  });
}
