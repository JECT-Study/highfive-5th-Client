import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/core/network/api_log_interceptor.dart';
import 'package:highfive/features/entry/data/repositories/live_entry_repository.dart';
import 'package:highfive/features/entry/data/services/live_entry_service.dart';

import '../../../../helpers/concert_http_adapter.dart';

const _base = '/api/v1/concerts/17/entry';
const _guest = {
  'bookingId': 31,
  'name': '테스트 관객',
  'phoneLast4': '5379',
  'quantity': 3,
  'remainingCount': 2,
  'invitedBandName': null,
  'status': 'ENTERED',
};
const _receipt = {..._guest, 'enteredAt': '2026-12-07T18:20:00'};

void main() {
  late Dio dio;
  late ConcertHttpAdapter http;
  late ResponseBody response;
  late LiveEntryRepository repository;
  final logs = <String>[];
  setUp(() {
    logs.clear();
    http = ConcertHttpAdapter((_) => response);
    dio = Dio(BaseOptions(baseUrl: 'https://entry.test'))
      ..httpClientAdapter = http
      ..interceptors.add(ApiLogInterceptor(log: logs.add));
    repository = LiveEntryRepository(LiveEntryService(dio));
  });
  tearDown(() => dio.close(force: true));

  test('입장 현황은 서버가 집계한 매수와 초과 여부를 사용한다', () async {
    response = concertResponse({
      'confirmedCount': 14,
      'enteredCount': 12,
      'salesLimit': 10,
      'overLimit': true,
    });
    final result = await repository.status(17);
    expect(http.requests.single.method, 'GET');
    expect(http.requests.single.path, '$_base/status');
    expect(result.confirmedCount, 14);
    expect(result.enteredCount, 12);
    expect(result.salesLimit, 10);
    expect(result.overLimit, isTrue);
  });

  test('입금자명 또는 예매자 이름 일부로 기기에서 검색하고 신청별로 구분한다', () async {
    const keyword = '검색용 입금자';
    response = concertResponse({
      'bookings': [
        {..._guest, 'depositorName': keyword, 'cancelState': null},
        {
          ..._guest,
          'bookingId': 42,
          'phoneLast4': '4268',
          'depositorName': keyword,
          'remainingCount': 0,
          'cancelState': null,
        },
        {
          ..._guest,
          'bookingId': 50,
          'depositorName': keyword,
          'status': 'PAYMENT_PENDING',
          'cancelState': null,
        },
        {
          ..._guest,
          'bookingId': 55,
          'name': keyword,
          'depositorName': '다른 입금자',
        },
      ],
    });
    final guests = await repository.search(17, '  검색용 ');
    expect(http.requests.single.method, 'GET');
    expect(
      http.requests.single.path,
      '/api/v1/concerts/17/ticket-page/bookings',
    );
    expect(http.requests.single.uri.query, isEmpty);
    expect(http.bodies.single, isNull);
    expect(guests.map((guest) => guest.bookingId), [31, 42, 50, 55]);
    expect(guests.map((guest) => guest.phoneLast4), [
      '5379',
      '4268',
      '5379',
      '5379',
    ]);
    expect(guests.first.remainingCount, 2);
    expect(guests.first.depositorName, keyword);
    expect(guests.first.invitedBandName, isNull);
    expect(guests.map((guest) => guest.canEnter), [true, false, false, true]);
    expect(logs.join(), isNot(contains(keyword)));
    expect(logs.join(), isNot(contains('5379')));
  });

  for (final (description, query, expectedIds) in [
    ('끝 4자리가 같은 신청은 각각 보여 준다', ' 0031 ', [31, 42]),
    ('끝 4자리의 일부만 입력하면 전화번호로 찾지 않는다', '031', <int>[]),
    ('전체 전화번호로는 찾지 않는다', '01000000031', <int>[]),
  ]) {
    test(description, () async {
      response = concertResponse({
        'bookings': [
          {..._guest, 'phoneLast4': '0031'},
          {..._guest, 'bookingId': 42, 'phoneLast4': '0031'},
          {..._guest, 'bookingId': 50, 'phoneLast4': '1031'},
        ],
      });
      final matches = await repository.search(17, query);
      expect(matches.map((guest) => guest.bookingId), expectedIds);
      expect(http.requests.single.uri.query, isEmpty);
      expect(http.bodies.single, isNull);
      expect(logs.join(), isNot(contains(query.trim())));
    });
  }

  test('빈 검색어로는 명단을 요청하지 않는다', () async {
    expect(await repository.search(17, '  '), isEmpty);
    expect(http.requests, isEmpty);
  });

  test('잔여 인원을 제공하지 않는 명단은 상태에 따라 입장 시도를 허용한다', () async {
    final row = {..._guest, 'depositorName': 'TEST 관객'}
      ..remove('remainingCount');
    response = concertResponse({
      'bookings': [
        for (final (index, status) in [
          'PAID',
          'ONSITE',
          'ENTERED',
          'PAYMENT_PENDING',
          'CANCELED',
        ].indexed)
          {...row, 'bookingId': index + 1, 'status': status},
      ],
    });
    final guests = await repository.search(17, 'test');
    expect(guests.every((guest) => guest.remainingCount == null), isTrue);
    expect(guests.map((guest) => guest.canEnter), [
      true,
      true,
      true,
      false,
      false,
    ]);
  });

  test('잔여 인원이 없거나 수량을 넘긴 영수증은 성공으로 판단하지 않는다', () async {
    final missing = {..._receipt}..remove('remainingCount');
    for (final data in [
      missing,
      {..._receipt, 'remainingCount': 4},
    ]) {
      response = concertResponse(data);
      await expectLater(repository.enterBooking(17, 31), throwsFormatException);
    }
  });

  test('QR은 POST 본문에만 넣고 서버가 돌려준 1인 입장 결과를 읽는다', () async {
    const qr = 'test-opaque-qr';
    response = concertResponse(_receipt);
    final receipt = await repository.scan(17, qr);
    expect(http.requests.single.method, 'POST');
    expect(http.requests.single.path, '$_base/scan');
    expect(http.requests.single.queryParameters, isEmpty);
    expect(http.bodies.single, {'qrToken': qr});
    expect(receipt.guest.bookingId, 31);
    expect(receipt.guest.quantity, 3);
    expect(receipt.guest.remainingCount, 2);
    expect(receipt.enteredAt, _receipt['enteredAt']);
    expect(logs.join(), isNot(contains(qr)));
  });

  test('현장 신청의 입금 확인 금액은 서버가 준 신청 전체 금액을 사용한다', () async {
    response = concertResponse({
      'bookings': [
        {
          ..._guest,
          'status': 'ONSITE',
          'amount': 24000,
          'depositorName': '현장 관객',
        },
      ],
    });
    final guest = (await repository.search(17, '현장')).single;
    expect(guest.amount, 24000);
    expect(guest.quantity, 3);
  });

  test('이름 입장은 선택한 신청 ID 하나를 대상으로 한다', () async {
    response = concertResponse(_receipt);
    final receipt = await repository.enterBooking(17, 31);
    expect(http.requests.single.method, 'POST');
    expect(http.requests.single.path, '$_base/bookings/31');
    expect(http.bodies.single, isNull);
    expect(receipt.guest.phoneLast4, '5379');
    expect(receipt.guest.remainingCount, 2);
  });

  for (final (status, code) in [
    (403, 'AUTH_005'),
    (404, 'ENTRY_001'),
    (400, 'ENTRY_002'),
    (409, 'ENTRY_003'),
    (409, 'ENTRY_004'),
    (409, 'ENTRY_005'),
  ]) {
    test('서버의 입장 거절 $code를 보존하고 POST를 반복하지 않는다', () async {
      response = concertResponse(null, status: status, code: code);
      final operation = code == 'ENTRY_005'
          ? repository.enterBooking(17, 31)
          : repository.scan(17, 'test-rejected-qr');
      await expectLater(
        operation,
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', code)
              .having((e) => e.statusCode, 'statusCode', status),
        ),
      );
      expect(http.requests, hasLength(1));
    });
  }

  test('깨진 응답을 빈 현황·빈 검색·입장 성공으로 바꾸지 않는다', () async {
    response = concertResponse({});
    await expectLater(repository.status(17), throwsFormatException);
    response = concertResponse({});
    await expectLater(repository.search(17, '테스트'), throwsFormatException);
    response = concertResponse({});
    await expectLater(repository.scan(17, 'test-token'), throwsFormatException);
    expect(http.requests, hasLength(3));
  });

  test('검색 결과의 전체 전화번호와 다른 신청의 입장 영수증을 화면에 전달하지 않는다', () async {
    response = concertResponse({
      'bookings': [
        {..._guest, 'phoneLast4': '01012345379'},
      ],
    });
    await expectLater(repository.search(17, '검색'), throwsFormatException);
    response = concertResponse({..._receipt, 'bookingId': 999});
    await expectLater(repository.enterBooking(17, 31), throwsFormatException);
    expect(logs.join(), isNot(contains('01012345379')));
    expect(http.requests, hasLength(2));
  });
}
