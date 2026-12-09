import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/bands/data/dto/band_profile_dto.dart';
import 'package:highfive/features/bands/data/services/band_profile_service.dart';
import 'package:highfive/features/bands/models/band_profile_form.dart';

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

(BandProfileService, _FakeAdapter) _service(
  int statusCode,
  Map<String, Object?> body,
) {
  final adapter = _FakeAdapter(statusCode, body);
  final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
    ..httpClientAdapter = adapter;
  return (BandProfileService(dio), adapter);
}

Map<String, Object?> _ok(Object data) => {
  'status': 200,
  'code': 'COMMON_000',
  'message': '요청이 성공했습니다.',
  'data': data,
};

void main() {
  test('GET bands/{id}의 코드·목록·팀원을 그대로 읽는다', () async {
    final (service, adapter) = _service(
      200,
      _ok({
        'bandId': 3,
        'name': '새벽세시',
        'genreCodes': ['ROCK', 'ETC'],
        'genreCustomName': '시티팝',
        'positionCodes': ['VOCAL'],
        'positionCustomName': null,
        'careerLevel': 'Y1_TO_3',
        'memberCount': 4,
        'regionCode': 'SEOUL',
        'districtCodes': ['11440'],
        'introduction': '홍대 밴드',
        'profileImageUrl': null,
        'snsLinks': ['https://instagram.com/dawn3'],
        'photos': ['https://img.test/1.jpg'],
        'videos': ['https://youtu.be/x'],
        'members': [
          {
            'userId': 7,
            'nickname': null,
            'profileImageUrl': null,
            'role': 'LEADER',
            'positionCodes': ['DRUM'],
            'positionCustomName': null,
          },
        ],
        'isMyBand': true,
        'myRole': 'LEADER',
        'inviteCode': 'K7QX',
      }),
    );

    final dto = await service.fetchProfile(3);

    expect(adapter.request!.method, 'GET');
    expect(adapter.request!.path, '/api/v1/bands/3');
    expect(dto.genreCodes, ['ROCK', 'ETC']);
    expect(dto.genreCustomName, '시티팝');
    expect(dto.districtCodes, ['11440']);
    expect(dto.videos, ['https://youtu.be/x']);
    expect(dto.members.single.nickname, isNull);
    expect(dto.members.single.role, 'LEADER');
    expect(dto.inviteCode, 'K7QX');
  });

  test('목록이 빠진 응답도 빈 목록으로 읽는다', () async {
    final (service, _) = _service(
      200,
      _ok({'bandId': 9001, 'name': '오프비트', 'isMyBand': false}),
    );

    final dto = await service.fetchProfile(9001);

    expect(dto.genreCodes, isEmpty);
    expect(dto.members, isEmpty);
    expect(dto.snsLinks, isEmpty);
    expect(dto.inviteCode, isNull);
  });

  test('없는 밴드는 BAND_004 ApiException으로 던진다', () async {
    final (service, _) = _service(404, {
      'status': 404,
      'code': 'BAND_004',
      'message': '밴드를 찾을 수 없습니다.',
    });

    await expectLater(
      service.fetchProfile(1),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 404)
            .having((e) => e.code, 'code', 'BAND_004'),
      ),
    );
  });

  test('GET bands/{id}/concerts의 공연을 읽고 미정 값은 null로 둔다', () async {
    final (service, adapter) = _service(
      200,
      _ok({
        'concerts': [
          {
            'concertId': 12,
            'title': '소음공장 합동공연',
            'posterImageUrl': null,
            'performDate': null,
            'startTime': null,
            'region': null,
            'status': 'PREPARING',
            'isHost': true,
            'teamCount': 3,
          },
        ],
      }),
    );

    final dto = await service.fetchConcerts(3);

    expect(adapter.request!.method, 'GET');
    expect(adapter.request!.path, '/api/v1/bands/3/concerts');
    final concert = dto.concerts.single;
    expect(concert.concertId, 12);
    expect(concert.performDate, isNull);
    expect(concert.status, 'PREPARING');
    expect(concert.isHost, isTrue);
    expect(concert.teamCount, 3);
  });

  test('공연이 없으면 빈 목록이다', () async {
    final (service, _) = _service(200, _ok({'concerts': <Object>[]}));

    expect((await service.fetchConcerts(3)).concerts, isEmpty);
  });

  test('PUT bands/{id}로 프로필을 통째로 보내고 직접입력은 고른 코드만 보낸다', () async {
    final (service, adapter) = _service(
      200,
      _ok({
        'bandId': 3,
        'name': '새벽 세시',
        'isMyBand': true,
        'myRole': 'MEMBER',
        'inviteCode': 'K7QX',
      }),
    );

    await service.updateProfile(
      3,
      BandUpdateRequestDto.fromForm(
        const BandProfileForm(
          name: '  새벽 세시 ',
          genreCodes: ['ROCK', 'ETC'],
          genreCustomName: ' 시티팝 ',
          positionCodes: ['VOCAL'],
          positionCustomName: '남은 값',
          careerLevel: 'Y1_TO_3',
          regionCode: 'SEOUL',
          districtCodes: ['11440'],
          introduction: ' 홍대 밴드 ',
          snsUrls: [' https://instagram.com/dawn3 ', ''],
          photoUrls: ['https://img.test/1.jpg'],
          videoUrls: ['https://youtu.be/x'],
        ),
      ),
    );

    expect(adapter.request!.method, 'PUT');
    expect(adapter.request!.path, '/api/v1/bands/3');
    expect(adapter.request!.data, {
      'name': '새벽 세시',
      'genreCodes': ['ROCK', 'ETC'],
      'genreCustomName': '시티팝',
      'positionCodes': ['VOCAL'],
      'positionCustomName': null,
      'careerLevel': 'Y1_TO_3',
      'regionCode': 'SEOUL',
      'districtCodes': ['11440'],
      'introduction': '홍대 밴드',
      'profileImageUrl': null,
      'snsLinks': ['https://instagram.com/dawn3'],
      'photos': ['https://img.test/1.jpg'],
      'videos': ['https://youtu.be/x'],
    });
  });

  test('팀원이 아니면 AUTH_005 ApiException으로 던진다', () async {
    final (service, _) = _service(403, {
      'status': 403,
      'code': 'AUTH_005',
      'message': '권한이 없습니다.',
    });

    await expectLater(
      service.updateProfile(
        3,
        BandUpdateRequestDto.fromForm(
          const BandProfileForm(
            name: '새벽세시',
            genreCodes: ['ROCK'],
            positionCodes: ['VOCAL'],
            careerLevel: 'Y1_TO_3',
            regionCode: 'SEOUL',
            districtCodes: ['ALL'],
            introduction: '소개',
          ),
        ),
      ),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'AUTH_005')),
    );
  });

  test('시·군·구는 DISTRICT와 시·도를 함께 요청한다', () async {
    final (service, adapter) = _service(
      200,
      _ok({
        'DISTRICT': [
          {'code': 'ALL', 'name': '서울 전체'},
          {'code': '11440', 'name': '마포구'},
        ],
      }),
    );

    final districts = await service.fetchDistricts('SEOUL');

    expect(adapter.request!.path, '/api/v1/codes');
    expect(adapter.request!.queryParameters, {
      'types': 'DISTRICT',
      'region': 'SEOUL',
    });
    expect([for (final d in districts) d.name], ['서울 전체', '마포구']);
  });

  test('GET users/me/bands를 사진·이름 목록으로 바꾼다', () async {
    final (service, adapter) = _service(
      200,
      _ok({
        'bands': [
          {
            'bandId': 3,
            'name': '새벽세시',
            'profileImageUrl': null,
            'role': 'LEADER',
            'inviteCode': 'K7QX',
          },
        ],
      }),
    );

    final bands = (await service.fetchMyBands()).toModel();

    expect(adapter.request!.path, '/api/v1/users/me/bands');
    expect(bands, [(bandId: 3, name: '새벽세시', profileImageUrl: null)]);
  });
}
