import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/bands/data/dto/band_create_dto.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_name_check_result.dart';

/// 네트워크 대신 정해진 응답을 돌려주고 받은 요청을 기록한다.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.statusCode, this.body);

  final int statusCode;
  final Map<String, Object?> body;
  RequestOptions? request;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

(BandService, _FakeAdapter) _service(
  int statusCode,
  Map<String, Object?> body,
) {
  final adapter = _FakeAdapter(statusCode, body);
  final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
    ..httpClientAdapter = adapter;
  return (BandService(dio), adapter);
}

Map<String, Object?> _ok(int status, Map<String, Object?> data) => {
  'status': status,
  'code': 'COMMON_000',
  'message': '요청이 성공했습니다.',
  'data': data,
};

const _request = BandCreateRequestDto(
  name: '새벽세시',
  genreCodes: ['ROCK', 'ETC'],
  genreCustomName: '시티팝',
  positionCodes: ['VOCAL', 'DRUM'],
  positionCustomName: null,
  careerLevel: 'Y1_TO_3',
  memberCount: 4,
  regionCode: 'SEOUL',
  introduction: null,
  profileImageUrl: null,
);

void main() {
  test('GET codes에 네 종류를 요청하고 서버 순서대로 선택지로 바꾼다', () async {
    final (service, adapter) = _service(
      200,
      _ok(200, {
        'GENRE': [
          {'code': 'ROCK', 'name': '록'},
          {'code': 'ETC', 'name': '기타'},
        ],
        'POSITION': [
          {'code': 'VOCAL', 'name': '보컬'},
        ],
        'CAREER_LEVEL': [
          {'code': 'UNDER_1Y', 'name': '1년 미만'},
          {'code': 'Y1_TO_3', 'name': '1~3년'},
        ],
        'REGION': [
          {'code': 'SEOUL', 'name': '서울'},
        ],
      }),
    );

    final options = (await service.fetchCodes()).toModel();

    expect(adapter.request?.method, 'GET');
    expect(adapter.request?.path, '/api/v1/codes');
    expect(adapter.request?.queryParameters, {
      'types': 'GENRE,POSITION,CAREER_LEVEL,REGION',
    });
    expect(options.genres, [
      (code: 'ROCK', label: '록'),
      (code: 'ETC', label: '기타'),
    ]);
    expect(options.positions, [(code: 'VOCAL', label: '보컬')]);
    expect(options.careerLevels, [
      (code: 'UNDER_1Y', label: '1년 미만'),
      (code: 'Y1_TO_3', label: '1~3년'),
    ]);
    expect(options.regions, [(code: 'SEOUL', label: '서울')]);
  });

  group('checkName', () {
    test('GET name-availability에 이름을 query로 보내고 결과를 읽는다', () async {
      final (service, adapter) = _service(
        200,
        _ok(200, {'available': true, 'reason': null}),
      );

      final response = await service.checkName('새벽세시');

      expect(adapter.request?.method, 'GET');
      expect(adapter.request?.path, '/api/v1/bands/name-availability');
      expect(adapter.request?.queryParameters, {'name': '새벽세시'});
      expect(response.toModel(), BandNameCheckResult.available);
    });

    test('available: false면 reason을 결과로 바꾼다', () async {
      for (final (reason, expected) in [
        ('INVALID_LENGTH', BandNameCheckResult.invalidLength),
        ('INVALID_CHARACTER', BandNameCheckResult.invalidCharacter),
        ('DUPLICATED', BandNameCheckResult.duplicated),
        ('SOMETHING_NEW', BandNameCheckResult.unavailable),
        (null, BandNameCheckResult.unavailable),
      ]) {
        final (service, _) = _service(
          200,
          _ok(200, {'available': false, 'reason': reason}),
        );

        final response = await service.checkName('새벽세시');

        expect(response.toModel(), expected, reason: '$reason');
      }
    });
  });

  group('createBand', () {
    test('POST bands에 본문을 보내고 밴드 ID·방 코드를 읽는다', () async {
      final (service, adapter) = _service(
        201,
        _ok(201, {'bandId': 12, 'name': '새벽세시', 'inviteCode': 'K7QX'}),
      );

      final response = await service.createBand(_request);

      expect(adapter.request?.method, 'POST');
      expect(adapter.request?.path, '/api/v1/bands');
      expect(adapter.request?.data, {
        'name': '새벽세시',
        'genreCodes': ['ROCK', 'ETC'],
        'genreCustomName': '시티팝',
        'positionCodes': ['VOCAL', 'DRUM'],
        'positionCustomName': null,
        'careerLevel': 'Y1_TO_3',
        'memberCount': 4,
        'regionCode': 'SEOUL',
        'introduction': null,
        'profileImageUrl': null,
      });
      expect(response.toModel(), (id: 12, name: '새벽세시', inviteCode: 'K7QX'));
    });

    test('409 BAND_001이면 ApiException으로 던진다', () async {
      final (service, _) = _service(409, {
        'status': 409,
        'code': 'BAND_001',
        'message': '이미 사용 중인 밴드 이름입니다.',
      });

      await expectLater(
        service.createBand(_request),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'statusCode', 409)
              .having((error) => error.code, 'code', 'BAND_001'),
        ),
      );
    });
  });
}
