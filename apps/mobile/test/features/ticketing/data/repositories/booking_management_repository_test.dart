import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/core/network/api_log_interceptor.dart';
import 'package:highfive/features/ticketing/data/repositories/booking_management_repository.dart';
import 'package:highfive/features/ticketing/data/services/booking_management_service.dart';
import 'package:highfive/features/ticketing/models/live_booking.dart';

import '../../../../helpers/concert_http_adapter.dart';

const _base = '/api/v1/concerts/84/ticket-page/bookings';
const _privatePhone = '01000005432';

Map<String, Object?> _booking({
  int id = 26,
  String status = 'PAYMENT_PENDING',
  String payType = 'ONLINE',
  String? cancelState,
}) => {
  'bookingId': id,
  'name': '예시 관객',
  'phoneLast4': '5432',
  'status': status,
  'quantity': 2,
  'depositorName': '테스트 입금자',
  'invitedBandId': null,
  'invitedBandName': null,
  'amount': 30000,
  'appliedAt': '2026-12-07T09:00:00+09:00',
  'paidAt': null,
  'payType': payType,
  'canceledAt': null,
  'cancelState': cancelState,
};

Map<String, Object?> _list(List<Map<String, Object?>> rows) => {
  'counts': {
    'PAYMENT_PENDING': 7,
    'PAID': 3,
    'ONSITE': 2,
    'ENTERED': 1,
    'CANCELED': 2,
  },
  'canManagePayment': false,
  'canViewPhone': true,
  'bookings': rows,
};

Map<String, Object?> _amount(int value, int canceled, int excluded) => {
  'amount': value,
  'canceledQuantity': canceled,
  'canceledAmount': excluded,
};

void main() {
  late ResponseBody Function(RequestOptions) respond;
  late ConcertHttpAdapter adapter;
  late BookingManagementRepository repository;
  late List<String> logs;

  setUp(() {
    logs = [];
    respond = (_) => concertResponse({});
    adapter = ConcertHttpAdapter((request) => respond(request));
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example'))
      ..httpClientAdapter = adapter
      ..interceptors.add(ApiLogInterceptor(log: logs.add));
    repository = BookingManagementRepository(BookingManagementService(dio));
    addTearDown(() => dio.close(force: true));
  });

  test('검색 결과가 한 건이어도 전체 상태별 수와 각 권한을 응답대로 유지한다', () async {
    respond = (_) => concertResponse(
      _list([
        _booking(),
        {..._booking(id: 27), 'depositorName': '다른 사람'},
      ]),
    );
    const keyword = '스트 입금';
    final list = await repository.list(
      84,
      status: LiveBookingStatus.paymentPending,
      keyword: keyword,
    );
    final request = adapter.requests.single;
    expect((request.method, request.path), ('GET', _base));
    expect(request.queryParameters, {'status': 'PAYMENT_PENDING'});
    expect(Uri.decodeFull(request.uri.toString()), isNot(contains(keyword)));
    expect(list.bookings.single.bookingId, 26);
    expect(list.bookings.single.phoneLast4, '5432');
    expect(list.bookings.single.invitedBandName, isNull);
    expect(list.counts[LiveBookingStatus.paymentPending], 7);
    expect(list.canManagePayment, isFalse);
    expect(list.canViewPhone, isTrue);
    expect(logs.join(), isNot(contains('테스트 입금자')));
    expect(logs.join(), isNot(contains(keyword)));
    expect(logs.join(), isNot(contains('5432')));
    expect(logs.join(), isNot(contains('예시 관객')));
  });

  test('신청자명도 대소문자 구분 없이 검색하고 초대 팀 ID를 보존한다', () async {
    respond = (_) => concertResponse(
      _list([
        {
          ..._booking(),
          'name': 'Viewer',
          'invitedBandId': 18,
          'invitedBandName': '같은 이름',
        },
        {..._booking(id: 27), 'invitedBandId': 27, 'invitedBandName': '같은 이름'},
      ]),
    );
    final list = await repository.list(84, keyword: '  VIEW  ');
    expect(list.bookings.single.bookingId, 26);
    expect(list.bookings.single.invitedBandId, 18);
    expect(adapter.requests.single.queryParameters, isEmpty);
  });

  test('검색·필터를 지정하지 않으면 전체 목록을 요청한다', () async {
    respond = (_) => concertResponse(_list([]));
    final result = await repository.list(84);
    expect(adapter.requests.single.queryParameters, isEmpty);
    expect(result.bookings, isEmpty);
  });

  test('입금 명령은 결제 방식이 아니라 유료 신청의 현재 상태로 제한한다', () async {
    respond = (_) => concertResponse(
      _list([
        _booking(),
        _booking(id: 27, status: 'ONSITE', payType: 'ONSITE'),
        _booking(id: 28, status: 'ENTERED'),
        _booking(id: 29, status: 'CANCELED', cancelState: 'REFUND_NEEDED'),
        _booking(id: 30, status: 'CANCELED', cancelState: 'CANCEL_DONE'),
        _booking(id: 31, status: 'PAID'),
        _booking(id: 32, status: 'PAID', payType: 'ONSITE'),
        _booking(id: 33, payType: 'ONSITE'),
        {..._booking(id: 34, status: 'PAID'), 'amount': 0},
        {..._booking(id: 35), 'amount': 0},
        _booking(
          id: 36,
          status: 'CANCELED',
          cancelState: 'PAYMENT_CHECK_NEEDED',
        ),
        {
          ..._booking(id: 37, status: 'CANCELED', cancelState: 'REFUND_NEEDED'),
          'amount': 0,
        },
      ]),
    );
    final rows = (await repository.list(84)).bookings;
    expect(rows.where((row) => row.canConfirm).map((row) => row.bookingId), [
      26,
      33,
    ]);
    expect(rows.where((row) => row.canRevert).map((row) => row.bookingId), [
      31,
      32,
    ]);
    expect(
      rows
          .where((row) => row.canCompleteCancellation)
          .map((row) => row.bookingId),
      [29, 36],
    );
  });

  test('팀별 집계는 참여 밴드와 초대 미선택의 취소분을 별도로 보존한다', () async {
    respond = (_) => concertResponse({
      'total': _amount(60000, 2, 30000),
      'bands': [
        {'bandId': 3, 'bandName': '첫 번째 팀', 'amount': _amount(45000, 1, 15000)},
      ],
      'none': _amount(15000, 1, 15000),
    });
    final summary = await repository.summary(84);
    expect(
      (adapter.requests.single.method, adapter.requests.single.path),
      ('GET', '$_base/summary'),
    );
    expect(summary.total.amount, 60000);
    expect(summary.bands.single.bandId, 3);
    expect(summary.bands.single.amount.amount, 45000);
    expect(summary.none.canceledQuantity, 1);
    expect(summary.total.canceledAmount, 30000);
  });

  test('상세 전화번호는 해당 신청의 전용 경로에서만 읽고 기록하지 않는다', () async {
    respond = (_) => concertResponse({
      'bookingId': 26,
      'name': '예시 관객',
      'phone': _privatePhone,
      'quantity': 2,
      'depositorName': '테스트 입금자',
      'status': 'PAID',
    });
    expect(await repository.phone(84, 26), _privatePhone);
    expect(
      (adapter.requests.single.method, adapter.requests.single.path),
      ('GET', '$_base/26/phone'),
    );
    expect(logs.join(), isNot(contains(_privatePhone)));
  });

  test('다른 신청의 번호·전화번호 형식 오류·명단에 섞인 전체 번호를 거부한다', () async {
    for (final (id, phone) in [(27, _privatePhone), (26, '010-0000-5432')]) {
      respond = (_) => concertResponse({
        'bookingId': id,
        'phone': phone,
        'name': '예시 관객',
        'quantity': 2,
        'depositorName': '테스트 입금자',
        'status': 'PAID',
      });
      await expectLater(
        repository.phone(84, 26),
        throwsA(predicate<Object>((e) => !e.toString().contains(phone))),
      );
    }
    respond = (_) => concertResponse(
      _list([
        {..._booking(), 'phoneLast4': _privatePhone},
      ]),
    );
    await expectLater(
      repository.list(84),
      throwsA(predicate<Object>((e) => !e.toString().contains(_privatePhone))),
    );
    expect(logs.join(), isNot(contains(_privatePhone)));
  });

  test('알 수 없는 신청 상태·결제 방식·취소 처리 값은 기존 권한으로 해석하지 않는다', () async {
    for (final item in [
      _booking(status: 'OTHER'),
      _booking(payType: 'OTHER'),
      _booking(status: 'CANCELED', cancelState: 'OTHER'),
    ]) {
      respond = (_) => concertResponse(_list([item]));
      await expectLater(repository.list(84), throwsA(anything));
    }
  });

  test('입금 확인의 단건·일괄 ID, 원복·취소 완료 요청은 각각 계약된 POST로 보낸다', () async {
    respond = (request) => concertResponse(
      request.path.endsWith('/confirm')
          ? {'confirmedCount': (request.data['bookingIds'] as List).length}
          : {},
    );
    await repository.confirm(84, [14]);
    await repository.confirm(84, [14, 26]);
    await repository.revertPayment(84, 26);
    await repository.completeCancellation(84, 26);
    expect(adapter.requests.map((r) => (r.method, r.path)), [
      ('POST', '$_base/confirm'),
      ('POST', '$_base/confirm'),
      ('POST', '$_base/26/revert-payment'),
      ('POST', '$_base/26/cancel-done'),
    ]);
    expect(adapter.bodies, [
      {
        'bookingIds': [14],
      },
      {
        'bookingIds': [14, 26],
      },
      null,
      null,
    ]);
  });

  test('입금 확인은 같은 신청을 중복 전송하지 않는다', () async {
    await expectLater(
      () => repository.confirm(84, [26, 26]),
      throwsA(anything),
    );
    expect(adapter.requests, isEmpty);
  });

  test('실제 입금 확인 건수가 요청보다 적으면 일괄 완료로 처리하지 않는다', () async {
    respond = (_) => concertResponse({'confirmedCount': 1});
    await expectLater(
      repository.confirm(84, [14, 26]),
      throwsA(isA<FormatException>()),
    );
    expect(adapter.requests, hasLength(1));
  });

  test('권한 거부는 오류 코드를 보존하고 서버 메시지의 개인정보는 노출하지 않는다', () async {
    respond = (_) => ResponseBody.fromString(
      jsonEncode({'status': 403, 'code': 'AUTH_005', 'message': _privatePhone}),
      403,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
    await expectLater(
      repository.phone(84, 26),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', 'AUTH_005')
            .having(
              (e) => e.toString(),
              '오류 문자열',
              isNot(contains(_privatePhone)),
            ),
      ),
    );
    expect(logs.join(), isNot(contains(_privatePhone)));
  });

  test('성공 HTTP 상태라도 서버의 응답 코드가 실패이면 빈 명단으로 간주하지 않는다', () async {
    respond = (_) => concertResponse(_list([]), code: 'COMMON_005');
    await expectLater(repository.list(84), throwsA(anything));
  });
}
