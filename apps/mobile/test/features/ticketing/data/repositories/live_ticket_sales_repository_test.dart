import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/ticketing/data/dto/live_ticket_page_dto.dart';
import 'package:highfive/features/ticketing/data/repositories/live_ticket_sales_repository.dart';
import 'package:highfive/features/ticketing/data/services/live_ticket_sales_service.dart';
import 'package:highfive/features/ticketing/models/live_ticket_page.dart';
import 'package:highfive/features/ticketing/models/ticket_sales_status.dart';

import '../../../../helpers/concert_http_adapter.dart';

void main() {
  late LiveTicketSalesRepository repository;
  late ConcertHttpAdapter adapter;

  void respondWith(
    ResponseBody Function(RequestOptions request) respond, {
    Future<Map<String, String>> Function()? positionLabels,
  }) {
    adapter = ConcertHttpAdapter(respond);
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter;
    repository = LiveTicketSalesRepository(
      LiveTicketSalesService(dio),
      positionLabels: positionLabels,
    );
    addTearDown(() => dio.close(force: true));
  }

  const basePath = '/api/v1/concerts/84/ticket-page';
  const draft = LiveTicketPageDraft(
    salesLimit: 30,
    bankName: ' 테스트은행 ',
    accountNumber: '000-000',
    accountHolder: '테스트',
    intro: '  ',
    policyConfirmed: true,
  );

  test('판매 일시 정지·재개·마감은 각각 본문 없는 요청을 한 번 보낸다', () async {
    respondWith((_) => concertResponse({}));

    await repository.changeSales(84, TicketSalesAction.pause);
    await repository.changeSales(84, TicketSalesAction.resume);
    await repository.changeSales(84, TicketSalesAction.close);

    expect(adapter.requests.map((r) => r.method), everyElement('POST'));
    expect(adapter.requests.map((r) => r.path), [
      '$basePath/pause',
      '$basePath/resume',
      '$basePath/close',
    ]);
    expect(adapter.requests.map((r) => r.followRedirects), everyElement(false));
    expect(adapter.bodies, [null, null, null]);
  });

  test('재생성은 생성 폼과 같은 요청으로 새 페이지 식별자와 슬러그를 받는다', () async {
    respondWith(
      (_) => concertResponse({
        'ticketPageId': 19,
        'slug': 'next-page',
        'created': true,
      }, status: 201),
    );

    await repository.recreate(84, draft);

    expect(adapter.requests.single.method, 'POST');
    expect(adapter.requests.single.path, '$basePath/recreate');
    expect(adapter.bodies.single, ticketPageRequest(draft));
  });

  test('재생성 성공 형식이 다르면 결과를 거절하고 다시 쓰지 않는다', () async {
    final responses = [
      concertResponse({
        'ticketPageId': 19,
        'slug': 'next-page',
        'created': true,
      }),
      concertResponse({
        'ticketPageId': 19,
        'slug': ' ',
        'created': true,
      }, status: 201),
      concertResponse({
        'ticketPageId': 19,
        'slug': 'next-page',
        'created': false,
      }, status: 201),
    ];
    var index = 0;
    respondWith((_) => responses[index++]);

    for (var i = 0; i < responses.length; i++) {
      await expectLater(
        repository.recreate(84, draft),
        throwsA(isA<UnknownApiException>()),
      );
      expect(adapter.requests.length, i + 1);
    }
  });

  test('계좌 주인 후보는 참여 팀 순서, 겸임 팀, 닉네임이 없는 멤버를 유지한다', () async {
    respondWith(
      (_) => concertResponse({
        'currentOwnerUserId': 52,
        'bands': [
          {
            'bandId': 8,
            'name': '오프닝',
            'members': [
              {
                'userId': 52,
                'nickname': null,
                'profileImageUrl': 'https://example.test/photo.jpg',
                'role': 'LEADER',
                'currentOwner': true,
                'positionCodes': ['VOCAL', 'CUSTOM', 'UNKNOWN'],
                'positionCustomName': '  바이올린  ',
                'otherBandNames': ['앙코르'],
              },
            ],
          },
          {'bandId': 2, 'name': '앙코르', 'members': []},
        ],
      }),
      positionLabels: () async => {'VOCAL': '보컬', 'CUSTOM': '직접입력'},
    );

    final result = await repository.candidates(84);

    expect(adapter.requests.single.method, 'GET');
    expect(adapter.requests.single.path, '$basePath/account-owner/candidates');
    expect(adapter.bodies.single, isNull);
    expect(result.currentOwnerUserId, 52);
    expect(result.bands.map((b) => b.id), [8, 2]);
    expect(result.bands.first.name, '오프닝');
    final member = result.bands.first.members.single;
    expect(member.id, 52);
    expect(member.nickname, isNull);
    expect(member.profileImageUrl, 'https://example.test/photo.jpg');
    expect(member.isLeader, isTrue);
    expect(member.currentOwner, isTrue);
    expect(member.positions, ['보컬', '바이올린']);
    expect(member.otherBandNames, ['앙코르']);
  });

  test('포지션 코드 조회가 실패해도 직접입력과 후보는 남긴다', () async {
    respondWith(
      (_) => concertResponse({
        'bands': [
          {
            'bandId': 1,
            'name': '공연 팀',
            'members': [
              {
                'userId': 8,
                'positionCodes': ['VOCAL', 'CUSTOM'],
                'positionCustomName': '카혼',
              },
            ],
          },
        ],
      }),
      positionLabels: () async => throw const UnknownApiException('코드 오류'),
    );
    final candidate = (await repository.candidates(84))
        .bands
        .single
        .members
        .single;
    expect(candidate.id, 8);
    expect(candidate.positions, ['카혼']);
    expect(candidate.isLeader, isFalse);
  });

  test('현재 주인이 없고 후보가 없으면 빈 목록을 허용한다', () async {
    respondWith(
      (_) => concertResponse({'currentOwnerUserId': null, 'bands': []}),
    );
    final result = await repository.candidates(84);
    expect(result.currentOwnerUserId, isNull);
    expect(result.bands, isEmpty);
  });

  test('후보 목록 형식이 손상되면 빈 목록으로 대체하지 않는다', () async {
    respondWith(
      (_) => concertResponse({
        'bands': [
          {'bandId': 8, 'name': '오프닝', 'members': '잘못된 타입'},
        ],
      }),
    );
    await expectLater(
      repository.candidates(84),
      throwsA(isA<UnknownApiException>()),
    );
  });

  test('계좌 주인 변경은 선택한 사용자 ID만 보내고 서버가 적용한 ID를 확인한다', () async {
    var returnedUserId = 52;
    respondWith((_) => concertResponse({'userId': returnedUserId}));
    await repository.changeOwner(84, 52);
    expect(adapter.requests.single.method, 'PUT');
    expect(adapter.requests.single.path, '$basePath/account-owner');
    expect(adapter.bodies.single, {'userId': 52});

    returnedUserId = 53;
    await expectLater(
      repository.changeOwner(84, 52),
      throwsA(isA<UnknownApiException>()),
    );
    expect(adapter.requests, hasLength(2));
  });

  test('계좌 주인 ID가 유효하지 않으면 요청을 보내지 않는다', () async {
    respondWith((_) => concertResponse({}));
    await expectLater(repository.changeOwner(84, 0), throwsArgumentError);
    expect(adapter.requests, isEmpty);
  });

  test('서버가 거부한 판매 변경은 오류 코드를 유지하고 재전송하지 않는다', () async {
    respondWith((_) => concertResponse(null, status: 409, code: 'TICKET_007'));
    await expectLater(
      repository.changeSales(84, TicketSalesAction.close),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'TICKET_007')),
    );
    expect(adapter.requests, hasLength(1));
  });
}
