import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/app.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/chat/data/repositories/remote_chat_repository.dart';
import 'package:highfive/features/chat/data/services/chat_service.dart';
import 'package:highfive/features/chat/presentation/views/concert_chat_room_view.dart';
import 'package:highfive/features/performances/data/repositories/dev_mock_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/presentation/views/concert_detail_view.dart';

import '../features/chat/data/chat_api_stub.dart';

const _lookup = 'GET /api/v1/chat-rooms/concerts/12';
const _room = 'GET /api/v1/chat-rooms/3';
final _open = find.byKey(const ValueKey('concert_chat_open'));

class _Session extends SessionViewModel {
  @override
  Future<Session?> build() async => const Session(accessToken: 'test');
}

Map<String, Object?> _roomDetail() => {
  ...chatDetailJson(),
  'type': 'CONCERT',
  'concertId': 12,
  'inquiryStatus': null,
  'recruitPostId': null,
  'targetBand': null,
  'inquirerBand': null,
  'participantBands': [
    {'bandId': 3, 'name': '오프비트'},
    {'bandId': 2, 'name': '소음공장'},
  ],
  'canLeave': false,
};

Future<GoRouter> _mount(
  WidgetTester tester,
  ChatApiStub api, {
  bool mock = false,
  bool forbidden = false,
}) async {
  final concertId = mock ? DevMockConcertRepository.mockConcertId : 12;
  final expiry = SessionExpiry();
  final performances = FakeConcertManagementRepository(
    FakeConcertRepository(
      concerts: [FakeConcertRepository.sample.copyWith(concertId: concertId)],
      forbiddenConcertIds: {if (forbidden) concertId},
    ),
    FakeConcertParticipantsRepository(
      participants: {concertId: FakeConcertParticipantsRepository.sample},
    ),
  );
  addTearDown(performances.endSession);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appEnvProvider.overrideWithValue(
          AppEnv(
            flavor: mock ? Flavor.dev : Flavor.prod,
            concertMockEnabled: mock,
            apiBaseUrl: '',
            kakaoNativeAppKey: '',
            googleIosClientId: '',
            googleServerClientId: '',
          ),
        ),
        sessionProvider.overrideWith(_Session.new),
        sessionExpiryProvider.overrideWithValue(expiry),
        sessionConcertRepositoryProvider.overrideWithValue(performances),
        chatRepositoryFactoryProvider.overrideWithValue(
          () => RemoteChatRepository(
            service: ChatService(chatTestDio(api)),
            myBands: chatTestMemberships(api),
            socket: FakeChatSocket(),
            readAccessToken: () async => 'test',
            expiry: expiry,
          ),
        ),
      ],
      child: const HighfiveApp(),
    ),
  );
  await tester.pumpAndSettle();
  final container = ProviderScope.containerOf(
    tester.element(find.byType(HighfiveApp)),
  );
  final router = container.read(routerProvider);
  router.go(AppRoutes.showOf('$concertId'));
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('공연 바로가기에서 조회한 방에 들어갔다가 같은 공연으로 복귀한다', (tester) async {
    final api = ChatApiStub()
      ..reply(_lookup, _roomDetail())
      ..reply(_room, _roomDetail())
      ..reply('GET /api/v1/chat-rooms/3/messages', chatPageJson([]))
      ..reply('GET /api/v1/chat-rooms', {'content': [], 'hasNext': false});
    final router = await _mount(tester, api);
    await tester.tap(_open);
    await tester.pumpAndSettle();

    expect(api.requestsTo(_lookup), hasLength(1));
    expect(router.state.matchedLocation, AppRoutes.chatRoomOf('3'));
    expect(find.byType(ConcertChatRoomView), findsOneWidget);
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, AppRoutes.showOf('12'));
    expect(find.byType(ConcertDetailView), findsOneWidget);
  });

  testWidgets('첫 합류 전에는 해당 공연에 머물고 안내한다', (tester) async {
    final api = ChatApiStub()..fail(_lookup, 404, 'CHAT_001');
    final router = await _mount(tester, api);
    await tester.tap(_open);
    await tester.pumpAndSettle();

    expect(api.requestsTo(_lookup), hasLength(1));
    expect(router.state.matchedLocation, AppRoutes.showOf('12'));
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.byType(ConcertChatRoomView), findsNothing);
  });

  testWidgets('대기 중 연타해도 한 번만 조회하며 떠난 공연의 결과로 이동하지 않는다', (tester) async {
    final api = ChatApiStub();
    final started = Completer<void>();
    final response = api.hold(_lookup, requested: started);
    final router = await _mount(tester, api);
    await tester.tap(_open);
    await tester.tap(_open);
    await tester.pump();
    await tester.idle();
    await started.future.timeout(chatTestTimeout);
    expect(api.requestsTo(_lookup), hasLength(1));

    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    response.complete(_roomDetail());
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, AppRoutes.home);
    expect(find.byType(ConcertChatRoomView), findsNothing);
  });

  testWidgets('명시적 목업 공연에는 원격 채팅방 진입을 노출하지 않는다', (tester) async {
    final api = ChatApiStub();
    await _mount(tester, api, mock: true);
    expect(find.byType(ConcertDetailView), findsOneWidget);
    expect(_open, findsNothing);
    expect(api.requests, isEmpty);
  });

  testWidgets('참여 권한이 없는 공연에서는 채팅방을 열 수 없다', (tester) async {
    final api = ChatApiStub();
    await _mount(tester, api, forbidden: true);
    expect(find.byKey(ConcertDetailView.forbiddenKey), findsOneWidget);
    expect(_open, findsNothing);
    expect(api.requests, isEmpty);
  });
}
