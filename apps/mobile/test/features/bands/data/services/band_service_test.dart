import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/bands/data/dto/band_create_dto.dart';
import 'package:highfive/features/bands/data/dto/band_join_dto.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';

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
  memberCount: 1,
  regionCode: 'SEOUL',
  districtCodes: ['11440', '11410'],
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

  test('DISTRICT는 고른 시·도만 조회하고 코드와 이름을 서버 순서로 읽는다', () async {
    final (service, adapter) = _service(
      200,
      _ok(200, {
        'DISTRICT': [
          {'code': 'ALL', 'name': '서울 전체'},
          {'code': '11440', 'name': '마포구'},
          {'code': '11410', 'name': '서대문구'},
        ],
      }),
    );

    final result = await service.fetchDistricts('SEOUL');

    expect(adapter.request?.method, 'GET');
    expect(adapter.request?.path, '/api/v1/codes');
    expect(adapter.request?.queryParameters, {
      'types': 'DISTRICT',
      'region': 'SEOUL',
    });
    expect(result.districts.map((item) => item.toModel()), [
      (code: 'ALL', label: '서울 전체'),
      (code: '11440', label: '마포구'),
      (code: '11410', label: '서대문구'),
    ]);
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
        'memberCount': 1,
        'regionCode': 'SEOUL',
        'districtCodes': ['11440', '11410'],
        'introduction': null,
        'profileImageUrl': null,
      });
      expect(response.toModel(), (id: 12, name: '새벽세시', inviteCode: 'K7QX'));
    });

    test('서버가 입력을 거절하면 ApiException으로 던진다', () async {
      final (service, _) = _service(400, {
        'status': 400,
        'code': 'COMMON_004',
        'message': '요청값이 올바르지 않습니다.',
      });

      await expectLater(
        service.createBand(_request),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'statusCode', 400)
              .having((error) => error.code, 'code', 'COMMON_004'),
        ),
      );
    });
  });

  group('preview', () {
    test('GET bands/preview에 방 코드를 쿼리로 보내고 밴드 요약을 읽는다', () async {
      final (service, adapter) = _service(
        200,
        _ok(200, {
          'bandId': 12,
          'name': '소음공장',
          'profileImageUrl': 'https://example.com/band.png',
          'leaderNickname': '김스피커',
          'genreCodes': ['ROCK', 'ETC'],
          'genreCustomName': '시티팝',
          'careerLevel': 'Y1_TO_3',
          'introduction': '홍대에서 활동하는 4인조 락 밴드예요.',
        }),
      );

      final response = await service.preview('K7QX');

      expect(adapter.request?.method, 'GET');
      expect(adapter.request?.path, '/api/v1/bands/preview');
      expect(adapter.request?.queryParameters, {'inviteCode': 'K7QX'});
      expect(response.bandId, 12);
      expect(response.name, '소음공장');
      expect(response.profileImageUrl, 'https://example.com/band.png');
      expect(response.leaderNickname, '김스피커');
      expect(response.genreCodes, ['ROCK', 'ETC']);
      expect(response.genreCustomName, '시티팝');
      expect(response.careerLevel, 'Y1_TO_3');
      expect(response.introduction, '홍대에서 활동하는 4인조 락 밴드예요.');
    });

    test('사진·대표자·장르가 비어 와도 읽는다', () async {
      final (service, _) = _service(
        200,
        _ok(200, {
          'bandId': 12,
          'name': '소음공장',
          'profileImageUrl': null,
          'leaderNickname': null,
          'genreCustomName': null,
          'careerLevel': 'UNDER_1Y',
          'introduction': '소개',
        }),
      );

      final response = await service.preview('K7QX');

      expect(response.profileImageUrl, isNull);
      expect(response.leaderNickname, isNull);
      expect(response.genreCodes, isEmpty);
    });

    test('이미 합류한 밴드면 ApiException으로 던진다', () async {
      final (service, _) = _service(409, {
        'status': 409,
        'code': 'BAND_003',
        'message': '이미 합류한 밴드입니다.',
      });

      await expectLater(
        service.preview('K7QX'),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'statusCode', 409)
              .having((error) => error.code, 'code', 'BAND_003'),
        ),
      );
    });
  });

  group('join', () {
    test('POST bands/join에 방 코드를 보내고 밴드 ID·이름을 읽는다', () async {
      final (service, adapter) = _service(
        200,
        _ok(200, {'bandId': 12, 'name': '소음공장'}),
      );

      final response = await service.join(
        const BandJoinRequestDto(inviteCode: 'K7QX'),
      );

      expect(adapter.request?.method, 'POST');
      expect(adapter.request?.path, '/api/v1/bands/join');
      expect(adapter.request?.data, {'inviteCode': 'K7QX'});
      expect(response.toModel(), (id: 12, name: '소음공장'));
    });

    test('없는 코드면 ApiException으로 던진다', () async {
      final (service, _) = _service(404, {
        'status': 404,
        'code': 'BAND_002',
        'message': '밴드를 찾을 수 없습니다.',
      });

      await expectLater(
        service.join(const BandJoinRequestDto(inviteCode: 'ZZZZ')),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'statusCode', 404)
              .having((error) => error.code, 'code', 'BAND_002'),
        ),
      );
    });
  });
}
