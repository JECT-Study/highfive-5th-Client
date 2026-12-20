import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_page_repository.dart';
import 'package:highfive/features/ticketing/data/services/live_ticket_page_service.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';

import '../../../../helpers/concert_http_adapter.dart';

const _path = '/api/v1/concerts/84/ticket-page';

Map<String, Object?> _page({
  String status = 'PAUSED',
  bool canManage = false,
}) => {
  'ticketPageId': 17,
  'slug': 'december-stage',
  'status': status,
  'autoClosesAt': '2026-12-21T00:05:00',
  'price': null,
  'free': true,
  'salesLimit': 80,
  'appliedCount': 12,
  'paidCount': 7,
  'remainingCount': 68,
  'cancelDeadline': '2026-12-20T00:03:00',
  'account': {
    'bankName': '테스트 은행',
    'accountNumber': '000-000',
    'accountHolder': '예시',
  },
  'contact': {'phone': null, 'link': 'https://contact.example'},
  'intro': '한겨울 공연',
  'notice': null,
  'accountOwner': {
    'userId': 35,
    'nickname': '테스트',
    'bandNames': ['첫째 팀', '둘째 팀'],
  },
  'concert': {
    'title': '겨울 공연',
    'genres': ['ROCK'],
    'performDate': '2026-12-21',
    'startTime': '00:05:00',
    'endTime': null,
    'region': 'SEOUL',
    'place': '테스트 공연장',
    'address': null,
    'posterImageUrl': null,
    'teams': [],
  },
  'canManage': canManage,
};

LiveTicketPageDraft _draft({DateTime? cancelDeadline}) => LiveTicketPageDraft(
  price: null,
  salesLimit: 80,
  bankName: '테스트 은행',
  accountNumber: '000-000',
  accountHolder: '예시',
  contactLink: 'https://contact.example',
  policyConfirmed: true,
  cancelDeadline: cancelDeadline,
);

void main() {
  late Dio dio;
  late RemoteLiveTicketPageRepository repository;

  ConcertHttpAdapter reply(ResponseBody response) {
    final adapter = ConcertHttpAdapter((_) => response);
    dio.httpClientAdapter = adapter;
    return adapter;
  }

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'https://ticket.test'));
    repository = RemoteLiveTicketPageRepository(LiveTicketPageService(dio));
  });
  tearDown(() => dio.close(force: true));

  test('참여 팀원 조회에서 판매 상태와 조회 권한, 무료·매수·한국 시각을 보존한다', () async {
    final adapter = reply(concertResponse(_page()));
    final page = (await repository.fetch(84))!;
    expect(adapter.requests.single.method, 'GET');
    expect(adapter.requests.single.path, _path);
    expect(adapter.bodies.single, isNull);
    expect(page.ticketPageId, 17);
    expect(page.slug, 'december-stage');
    expect(page.concertTitle, '겨울 공연');
    expect(page.status, TicketSalesStatus.paused);
    expect(page.canManage, isFalse);
    expect(page.price, isNull);
    expect(page.accountOwner?.userId, 35);
    expect(page.accountOwner?.nickname, '테스트');
    expect(page.accountOwner?.bandNames, ['첫째 팀', '둘째 팀']);
    expect(
      [page.salesLimit, page.appliedCount, page.paidCount, page.remainingCount],
      [80, 12, 7, 68],
    );
    expect(page.cancelDeadline.toUtc(), DateTime.utc(2026, 12, 19, 15, 3));
    expect(page.autoClosesAt.toUtc(), DateTime.utc(2026, 12, 20, 15, 5));
  });

  test('판매 불가 상태와 판매 관리 권한을 서로 독립적으로 읽는다', () async {
    reply(concertResponse(_page(status: 'CLOSED', canManage: true)));
    final page = (await repository.fetch(84))!;
    expect(page.status, TicketSalesStatus.closed);
    expect(page.canManage, isTrue);
  });

  test('페이지 미개설 응답만 생성 가능한 빈 상태로 읽는다', () async {
    reply(concertResponse(null, status: 404, code: 'TICKET_001'));
    expect(await repository.fetch(84), isNull);
  });
  for (final (status, code) in [
    (404, 'CONCERT_001'),
    (403, 'AUTH_005'),
    (500, 'TICKET_001'),
  ]) {
    test('$status $code 응답을 빈 티켓으로 바꾸지 않는다', () async {
      reply(concertResponse(null, status: status, code: code));
      await expectLater(
        repository.fetch(84),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', status)
              .having((e) => e.code, 'code', code),
        ),
      );
    });
  }

  for (final code in [201, 200]) {
    test(
      '생성 POST가 ${code == 201 ? "신규" : "기존"} 페이지를 반환하고 취소 마감을 한국 시각으로 보낸다',
      () async {
        final adapter = reply(
          concertResponse({
            'ticketPageId': 17,
            'slug': 'december-stage',
            'created': code == 201,
          }, status: code),
        );
        await repository.create(
          84,
          _draft(cancelDeadline: DateTime.utc(2026, 12, 19, 15, 3)),
        );
        expect(adapter.requests.single.method, 'POST');
        expect(adapter.requests.single.path, _path);
        final fields = adapter.bodies.single! as Map<String, dynamic>;
        expect(fields['price'], isNull);
        expect(fields['salesLimit'], 80);
        expect(fields['policyConfirmed'], isTrue);
        expect(fields['bankName'], '테스트 은행');
        expect(fields['accountNumber'], '000-000');
        expect(fields['accountHolder'], '예시');
        expect(fields['contactPhone'], isNull);
        expect(fields['contactLink'], 'https://contact.example');
        // 서버는 오프셋이 없는 LocalDateTime을 사용한다.
        expect(
          fields['cancelDeadline'],
          matches(RegExp(r'^2026-12-20T00:03:00(?:\.0+)?$')),
        );
      },
    );
  }

  test('같은 공연의 생성이 끝나기 전에는 한 번만 보내고 다음 요청은 다시 전송한다', () async {
    final arrived = Completer<void>();
    final release = Completer<void>();
    dio.interceptors.add(
      InterceptorsWrapper(
        onResponse: (response, handler) async {
          if (!arrived.isCompleted) arrived.complete();
          await release.future;
          handler.next(response);
        },
      ),
    );
    final adapter = ConcertHttpAdapter(
      (_) => concertResponse({
        'ticketPageId': 17,
        'slug': 'december-stage',
        'created': false,
      }),
    );
    dio.httpClientAdapter = adapter;

    final first = repository.create(84, _draft());
    await arrived.future;
    final overlapping = repository.create(84, _draft());
    release.complete();
    await Future.wait([first, overlapping]);
    expect(adapter.requests, hasLength(1));

    await repository.create(84, _draft());
    expect(adapter.requests, hasLength(2));
    expect(
      adapter.requests.map((r) => (r.method, r.path)),
      everyElement(('POST', _path)),
    );
  });

  test('생성 완료 식별자가 없는 2xx 응답을 성공으로 확정하지 않는다', () {
    reply(
      concertResponse({'slug': 'december-stage', 'created': true}, status: 201),
    );
    return expectLater(
      repository.create(84, _draft()),
      throwsA(isA<FormatException>()),
    );
  });

  test('무료 티켓은 응답에 계좌가 있어도 계좌를 노출하지 않는다', () async {
    reply(concertResponse(_page()));
    expect((await repository.fetch(84))!.account, isNull);
  });

  Map<String, Object?> paid(Object? account) => _page()
    ..['price'] = 15000
    ..['free'] = false
    ..['account'] = account;

  test('유료 티켓은 은행·계좌번호·예금주를 공백 제거 후 읽고 입금 담당자와 구분한다', () async {
    reply(
      concertResponse(
        paid({
          'bankName': ' 가나은행 ',
          'accountNumber': ' 111-222 ',
          'accountHolder': ' 홍길동 ',
        }),
      ),
    );
    final page = (await repository.fetch(84))!;
    expect(page.price, 15000);
    expect(page.account?.bankName, '가나은행');
    expect(page.account?.accountNumber, '111-222');
    expect(page.account?.accountHolder, '홍길동');
    expect(page.accountOwner?.nickname, '테스트');
    expect(page.account.toString(), isNot(contains('111-222')));
  });

  for (final account in <Object?>[
    null,
    'text',
    {'bankName': '가나은행', 'accountNumber': '111-222'},
    {'bankName': '가나은행', 'accountNumber': '  ', 'accountHolder': '홍길동'},
    {'bankName': '가나은행', 'accountNumber': 1, 'accountHolder': '홍길동'},
  ]) {
    test('유료 티켓의 계좌가 불완전하면 계좌만 비우고 티켓은 유지한다', () async {
      reply(concertResponse(paid(account)));
      final page = (await repository.fetch(84))!;
      expect(page.ticketPageId, 17);
      expect(page.price, 15000);
      expect(page.account, isNull);
    });
  }

  test('서버에서 판매 상태나 권한을 주지 않은 응답을 생성 가능 상태로 간주하지 않는다', () {
    reply(concertResponse(_page()..remove('canManage')));
    return expectLater(repository.fetch(84), throwsA(isA<FormatException>()));
  });
}
