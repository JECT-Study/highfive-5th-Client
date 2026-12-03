import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/app.dart';
import 'package:highfive/app/band_profile_inquiry_button.dart';
import 'package:highfive/app/chat_composition.dart';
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
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';
import 'package:highfive/features/chat/presentation/views/chat_room_view.dart';
import 'package:highfive/features/performances/data/repositories/dev_mock_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/presentation/views/concert_band_profile_view.dart';
import 'package:highfive/features/recruitments/models/recruit_band_summary.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';

import '../features/chat/data/chat_api_stub.dart';
import '../features/recruitments/fake_recruit_post_list_repository.dart';

const _memberships = 'GET /api/v1/users/me/bands';
const _inquire = 'POST /api/v1/chat-rooms/band-inquiries';
const _room = {'chatRoomId': 3, 'created': false};
final _open = find.byKey(const ValueKey('bandInquiry_open'));
final _submit = find.byKey(const ValueKey('bandInquiry_submit'));
Finder _sender(int id) => find.byKey(ValueKey('bandInquiry_sender_$id'));

Map<String, Object?> _band(int id, {bool leader = true}) => {
  'bandId': id,
  'name': '밴드 $id',
  'role': leader ? 'LEADER' : 'MEMBER',
  'profileImageUrl': null,
};

class _Session extends SessionViewModel {
  @override
  Future<Session?> build() async => const Session(accessToken: 'test');
}

RemoteChatRepository _repository(ChatApiStub api, SessionExpiry expiry) {
  final repository = RemoteChatRepository(
    service: ChatService(chatTestDio(api)),
    myBands: chatTestMemberships(api),
    socket: FakeChatSocket(),
    readAccessToken: () async => 'test',
    expiry: expiry,
  );
  addTearDown(repository.dispose);
  return repository;
}

Future<ProviderContainer> _mountButton(
  WidgetTester tester,
  ChatApiStub api,
  List<String> opened,
) async {
  final container = ProviderContainer(
    overrides: [
      chatRemoteRepositoryProvider.overrideWithValue(
        _repository(api, SessionExpiry()),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: BandProfileInquiryButton(
            targetBandId: 9001,
            onOpenRoom: opened.add,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> _openSheet(WidgetTester tester) async {
  await tester.ensureVisible(_open);
  await tester.tap(_open);
  await tester.pumpAndSettle();
}

Future<ProviderContainer> _mountRoute(
  WidgetTester tester,
  ChatApiStub api, {
  required String location,
  int concertId = 12,
  FakeRecruitPostListRepository? recruitments,
  bool mock = false,
}) async {
  final expiry = SessionExpiry();
  final repository = _repository(api, expiry);
  final store = FakeConcertManagementRepository(
    FakeConcertRepository(
      concerts: [FakeConcertRepository.sample.copyWith(concertId: concertId)],
    ),
    FakeConcertParticipantsRepository(
      participants: {concertId: FakeConcertParticipantsRepository.sample},
    ),
  );
  addTearDown(store.endSession);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (recruitments != null)
          recruitPostListRepositoryProvider.overrideWithValue(recruitments),
        appEnvProvider.overrideWithValue(
          AppEnv(
            flavor: mock ? Flavor.dev : Flavor.prod,
            apiBaseUrl: '',
            kakaoNativeAppKey: '',
            googleIosClientId: '',
            googleServerClientId: '',
            concertMockEnabled: mock,
          ),
        ),
        sessionProvider.overrideWith(_Session.new),
        sessionExpiryProvider.overrideWithValue(expiry),
        sessionConcertRepositoryProvider.overrideWithValue(store),
        chatRepositoryFactoryProvider.overrideWithValue(() => repository),
      ],
      child: const HighfiveApp(),
    ),
  );
  await tester.pumpAndSettle();
  final container = ProviderScope.containerOf(
    tester.element(find.byType(HighfiveApp)),
  );
  container.read(routerProvider).go(location);
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('대표 밴드를 직접 고르고 요청이 실패해도 같은 밴드로 다시 시도한다', (tester) async {
    final api = ChatApiStub()
      ..reply(_memberships, {
        'bands': [_band(5), _band(7), _band(8, leader: false)],
      })
      ..offline(_inquire)
      ..reply(_inquire, _room);
    final opened = <String>[];
    await _mountButton(tester, api, opened);
    await _openSheet(tester);
    expect(_sender(5), findsOneWidget);
    expect(_sender(7), findsOneWidget);
    expect(_sender(8), findsNothing);
    expect(tester.widget<AppButton>(_submit).onPressed, isNull);
    await tester.tap(_sender(7));
    await tester.pump();
    await tester.tap(_submit);
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    expect(api.requestsTo(_inquire), hasLength(1));

    await tester.tap(_submit);
    await tester.pumpAndSettle();
    expect(api.requestsTo(_inquire).map((r) => r.data), [
      {'targetBandId': 9001, 'bandId': 7},
      {'targetBandId': 9001, 'bandId': 7},
    ]);
    expect(opened, ['3']);
  });

  testWidgets('대표 밴드가 하나여도 직접 눌러야 하고 같은 요청은 한 번만 보낸다', (tester) async {
    final api = ChatApiStub()
      ..reply(_memberships, {
        'bands': [_band(5)],
      });
    final requested = Completer<void>();
    final held = api.hold(_inquire, requested: requested);
    final opened = <String>[];
    await _mountButton(tester, api, opened);
    await _openSheet(tester);
    expect(api.requestsTo(_inquire), isEmpty);
    await tester.tap(_submit);
    await tester.tap(_submit);
    await tester.pump();
    await tester.idle();
    await tester.pump();
    expect(requested.isCompleted, isTrue);
    expect(api.requestsTo(_inquire), hasLength(1));
    held.complete(_room);
    await tester.pumpAndSettle();
    expect(opened, ['3']);
  });

  for (final targetIsMine in [false, true]) {
    testWidgets('대표 밴드가 없거나 상대가 내 밴드면 문의 버튼을 숨긴다 (내 밴드 $targetIsMine)', (
      tester,
    ) async {
      final api = ChatApiStub()
        ..reply(_memberships, {
          'bands': targetIsMine
              ? [_band(5), _band(9001, leader: false)]
              : [_band(8, leader: false)],
        });
      final opened = <String>[];
      await _mountButton(tester, api, opened);
      expect(_open, findsNothing);
      expect(api.requestsTo(_memberships), isNotEmpty);
      expect(api.requestsTo(_inquire), isEmpty);
      expect(opened, isEmpty);
    });
  }

  testWidgets('밴드 선택 뒤 대표 권한이 회수되면 문의를 보내지 않고 다시 누를 수 없다', (tester) async {
    final api = ChatApiStub()
      ..reply(_memberships, {
        'bands': [_band(5)],
      });
    final opened = <String>[];
    await _mountButton(tester, api, opened);
    await _openSheet(tester);
    api.reply(_memberships, {
      'bands': [_band(5, leader: false)],
    });
    await tester.tap(_submit);
    await tester.pumpAndSettle();

    expect(api.requestsTo(_memberships).length, greaterThan(1));
    expect(api.requestsTo(_inquire), isEmpty);
    expect(opened, isEmpty);
    expect(_submit, findsNothing);
  });

  testWidgets('응답 대기 중 로그인 세션이 교체되면 이전 방으로 이동하지 않는다', (tester) async {
    final api = ChatApiStub()
      ..reply(_memberships, {
        'bands': [_band(5)],
      });
    final requested = Completer<void>();
    final held = api.hold(_inquire, requested: requested);
    final opened = <String>[];
    final container = await _mountButton(tester, api, opened);
    await _openSheet(tester);
    await tester.tap(_submit);
    await tester.pump();
    await tester.idle();
    await tester.pump();
    expect(requested.isCompleted, isTrue);
    final nextApi = ChatApiStub()..reply(_memberships, {'bands': []});
    container.updateOverrides([
      chatRemoteRepositoryProvider.overrideWithValue(
        _repository(nextApi, SessionExpiry()),
      ),
    ]);
    await tester.pump();
    held.complete(_room);
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('공연 참여 밴드 프로필에서 기존 문의방 주소로 이동한다', (tester) async {
    final api = ChatApiStub()
      ..reply(_memberships, {
        'bands': [_band(3)],
      })
      ..reply(_inquire, _room)
      ..reply('GET /api/v1/chat-rooms', {'content': [], 'hasNext': false})
      ..reply('GET /api/v1/chat-rooms/3', {
        ...chatDetailJson(myBandIds: [3]),
        'inquiryStatus': null,
        'recruitPostId': null,
        'concertId': null,
        'concertTitle': null,
        'targetBand': {'bandId': 9001, 'name': '상대 밴드'},
        'inquirerBand': {'bandId': 3, 'name': '내 밴드'},
      })
      ..reply('GET /api/v1/chat-rooms/3/messages', chatPageJson([]));
    final container = await _mountRoute(
      tester,
      api,
      location: AppRoutes.showBandOf('12', '9001'),
    );
    await _openSheet(tester);
    await tester.tap(_submit);
    await tester.pumpAndSettle();
    expect(
      container.read(routerProvider).state.matchedLocation,
      AppRoutes.chatRoomOf('3'),
    );
    expect(find.byType(ChatRoomView), findsOneWidget);
    expect(api.requestsTo(_inquire).single.data, {
      'targetBandId': 9001,
      'bandId': 3,
    });
    expect(tester.takeException(), isNull);
  });

  for (final search in [false, true]) {
    testWidgets('팀 목록의 문의는 선택한 상대 밴드를 보낸다 (검색 $search)', (tester) async {
      final api = ChatApiStub()
        ..reply(_memberships, {
          'bands': [_band(3)],
        })
        ..offline(_inquire);
      final teams = FakeRecruitPostListRepository(
        bands: const [
          RecruitBandSummary(
            bandId: 9001,
            name: '상대 밴드',
            profileImageUrl: null,
            genres: [],
            careerLabel: null,
            regionCode: null,
            memberCount: 2,
          ),
        ],
      );
      await _mountRoute(
        tester,
        api,
        location: search ? AppRoutes.recruitSearch : AppRoutes.recruit,
        recruitments: teams,
      );
      if (search) {
        await tester.enterText(find.byType(EditableText), '상대');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        expect(teams.bandRequests.last.filter.keyword, '상대');
      }
      await tester.tap(find.text('팀 1'));
      await tester.pumpAndSettle();
      await _openSheet(tester);
      await tester.tap(_submit);
      await tester.pumpAndSettle();
      expect(api.requestsTo(_inquire).single.data, {
        'targetBandId': 9001,
        'bandId': 3,
      });
      expect(tester.takeException(), isNull);
    });
  }

  for (final mock in [false, true]) {
    testWidgets('내 밴드와 명시적 목업 공연은 문의 버튼을 열지 않는다 (목업 $mock)', (tester) async {
      final api = ChatApiStub()
        ..reply(_memberships, {
          'bands': [_band(3)],
        });
      final concertId = mock ? DevMockConcertRepository.mockConcertId : 12;
      await _mountRoute(
        tester,
        api,
        location: AppRoutes.showBandOf('$concertId', mock ? '9001' : '3'),
        concertId: concertId,
        mock: mock,
      );
      expect(find.byType(ConcertBandProfileView), findsOneWidget);
      expect(_open, findsNothing);
      if (mock) expect(api.requestsTo(_memberships), isEmpty);
      expect(api.requestsTo(_inquire), isEmpty);
    });
  }
}
