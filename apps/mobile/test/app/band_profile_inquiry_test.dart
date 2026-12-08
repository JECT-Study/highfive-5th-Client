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
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/views/band_profile_view.dart';
import 'package:highfive/features/bands/presentation/widgets/band_member_menu_sheet.dart';
import 'package:highfive/features/chat/data/repositories/remote_chat_repository.dart';
import 'package:highfive/features/chat/data/services/chat_service.dart';
import 'package:highfive/features/chat/presentation/views/chat_room_view.dart';
import 'package:highfive/features/performances/data/repositories/dev_mock_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/host_band_repository.dart';
import 'package:highfive/features/performances/presentation/providers/concert_creation_providers.dart';
import 'package:highfive/features/performances/presentation/views/concert_band_profile_view.dart';
import 'package:highfive/features/recruitments/models/recruit_band_summary.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';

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

Future<void> _tapInquire(WidgetTester tester) async {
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
  bool chatFake = false,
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
        bandProfileRepositoryProvider.overrideWithValue(
          FakeBandProfileRepository(),
        ),
        hostBandRepositoryProvider.overrideWithValue(
          const FakeHostBandRepository(),
        ),
        if (recruitments != null)
          recruitPostListRepositoryProvider.overrideWithValue(recruitments),
        appEnvProvider.overrideWithValue(
          AppEnv(
            flavor: mock || chatFake ? Flavor.dev : Flavor.prod,
            apiBaseUrl: '',
            kakaoNativeAppKey: '',
            googleIosClientId: '',
            googleServerClientId: '',
            concertMockEnabled: mock,
            chatFakeEnabled: chatFake,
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
    await _tapInquire(tester);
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

  testWidgets('대표 밴드가 하나면 첫 문의 탭으로 선택창 없이 한 번만 보낸다', (tester) async {
    final api = ChatApiStub()
      ..reply(_memberships, {
        'bands': [_band(5)],
      });
    final requested = Completer<void>();
    final held = api.hold(_inquire, requested: requested);
    final opened = <String>[];
    await _mountButton(tester, api, opened);
    expect(api.requestsTo(_inquire), isEmpty);
    await tester.tap(_open);
    await tester.tap(_open);
    await tester.pump();
    await tester.idle();
    await tester.pump();
    expect(requested.isCompleted, isTrue);
    expect(api.requestsTo(_inquire), hasLength(1));
    expect(_submit, findsNothing);
    held.complete(_room);
    await tester.pumpAndSettle();
    expect(opened, ['3']);
  });

  testWidgets('버튼을 표시한 뒤 대표 밴드가 늘면 두 후보를 고를 때까지 보내지 않는다', (tester) async {
    final api = ChatApiStub()
      ..reply(_memberships, {
        'bands': [_band(5)],
      })
      ..reply(_inquire, _room);
    final opened = <String>[];
    await _mountButton(tester, api, opened);
    api.reply(_memberships, {
      'bands': [_band(5), _band(7)],
    });

    await _tapInquire(tester);
    expect(api.requestsTo(_inquire), isEmpty);
    expect(_sender(5), findsOneWidget);
    expect(_sender(7), findsOneWidget);
    await tester.tap(_sender(7));
    await tester.pump();
    await tester.tap(_submit);
    await tester.pumpAndSettle();
    expect(api.requestsTo(_inquire).single.data, {
      'targetBandId': 9001,
      'bandId': 7,
    });
    expect(opened, ['3']);
  });

  testWidgets('전송 직전 검증에서 두 번째 대표 밴드가 생기면 선택한 뒤에만 보낸다', (tester) async {
    final api = ChatApiStub()
      ..reply(_memberships, {
        'bands': [_band(5)],
      })
      ..reply(_inquire, _room);
    final opened = <String>[];
    await _mountButton(tester, api, opened);
    api
      ..reply(_memberships, {
        'bands': [_band(5)],
      })
      ..reply(_memberships, {
        'bands': [_band(5), _band(7)],
      });

    await _tapInquire(tester);
    expect(api.requestsTo(_inquire), isEmpty);
    expect(_sender(5), findsOneWidget);
    expect(_sender(7), findsOneWidget);
    expect(tester.widget<AppButton>(_submit).onPressed, isNull);
    await tester.tap(_sender(7));
    await tester.pump();
    await tester.tap(_submit);
    await tester.pumpAndSettle();
    expect(api.requestsTo(_inquire).single.data, {
      'targetBandId': 9001,
      'bandId': 7,
    });
    expect(opened, ['3']);
  });

  for (final manual in [false, true]) {
    testWidgets('최종 권한 조회 중 화면이나 선택창을 닫으면 문의를 전송하지 않는다 (수동 선택 $manual)', (
      tester,
    ) async {
      final bands = {
        'bands': [_band(5), if (manual) _band(7)],
      };
      final api = ChatApiStub()
        ..reply(_memberships, bands)
        ..reply(_inquire, _room);
      final opened = <String>[];
      await _mountButton(tester, api, opened);
      if (manual) {
        await _tapInquire(tester);
        await tester.tap(_sender(5));
        await tester.pump();
      } else {
        // 버튼을 누른 뒤 후보 수를 확인하는 첫 조회까지는 성공한다.
        api.reply(_memberships, bands);
      }
      final started = Completer<void>();
      final finalLookup = api.hold(_memberships, requested: started);
      await tester.tap(manual ? _submit : _open);
      await tester.pump();
      await tester.idle();
      await tester.pump();
      expect(started.isCompleted, isTrue);
      if (manual) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(_submit, findsNothing);
      } else {
        await tester.pumpWidget(const SizedBox.shrink());
      }
      finalLookup.complete(bands);
      await tester.pumpAndSettle();
      expect(api.requestsTo(_inquire), isEmpty);
      expect(opened, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('권한 조회 중 화면을 떠나면 늦은 응답으로 전송하거나 선택창을 열지 않는다', (tester) async {
    final api = ChatApiStub()
      ..reply(_memberships, {
        'bands': [_band(5)],
      });
    final opened = <String>[];
    await _mountButton(tester, api, opened);
    final started = Completer<void>();
    final lookup = api.hold(_memberships, requested: started);
    await tester.tap(_open);
    await tester.pump();
    await tester.idle();
    await tester.pump();
    expect(started.isCompleted, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    lookup.complete({
      'bands': [_band(5)],
    });
    await tester.pumpAndSettle();

    expect(opened, isEmpty);
    expect(api.requestsTo(_inquire), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('선택창을 닫고 다시 누르면 최신 단일 밴드로 한 번만 문의한다', (tester) async {
    final api = ChatApiStub()
      ..reply(_memberships, {
        'bands': [_band(5), _band(7)],
      })
      ..reply(_inquire, _room);
    final opened = <String>[];
    await _mountButton(tester, api, opened);
    await _tapInquire(tester);
    expect(_submit, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(api.requestsTo(_inquire), isEmpty);

    final started = Completer<void>();
    final lookup = api.hold(_memberships, requested: started);
    await tester.tap(_open);
    await tester.pump();
    await tester.idle();
    await tester.pump();
    expect(started.isCompleted, isTrue);
    expect(_submit, findsNothing);
    final updated = {
      'bands': [_band(7)],
    };
    api.reply(_memberships, updated);
    lookup.complete(updated);
    await tester.pumpAndSettle();
    expect(api.requestsTo(_inquire).single.data, {
      'targetBandId': 9001,
      'bandId': 7,
    });
    expect(opened, ['3']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('단일 밴드 문의가 실패하면 문의 버튼에서 다시 보낼 수 있다', (tester) async {
    final api = ChatApiStub()
      ..reply(_memberships, {
        'bands': [_band(5)],
      })
      ..offline(_inquire)
      ..reply(_inquire, _room);
    final opened = <String>[];
    await _mountButton(tester, api, opened);
    await _tapInquire(tester);
    expect(_submit, findsNothing);
    expect(opened, isEmpty);
    await _tapInquire(tester);
    expect(api.requestsTo(_inquire), hasLength(2));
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

  testWidgets('버튼 표시 뒤 대표 권한이 회수되면 문의를 보내지 않고 다시 누를 수 없다', (tester) async {
    final api = ChatApiStub()
      ..reply(_memberships, {
        'bands': [_band(5)],
      });
    final opened = <String>[];
    await _mountButton(tester, api, opened);
    api.reply(_memberships, {
      'bands': [_band(5, leader: false)],
    });
    await tester.tap(_open);
    await tester.pumpAndSettle();

    expect(api.requestsTo(_memberships).length, greaterThan(1));
    expect(api.requestsTo(_inquire), isEmpty);
    expect(opened, isEmpty);
    expect(_open, findsNothing);
  });

  testWidgets('팀 검색을 열어 둔 채 마지막 대표 권한을 위임하면 돌아왔을 때 문의 버튼이 사라진다', (
    tester,
  ) async {
    final api = ChatApiStub()
      ..reply(_memberships, {
        'bands': [_band(3)],
      });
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
    final container = await _mountRoute(
      tester,
      api,
      location: AppRoutes.recruitSearch,
      recruitments: teams,
    );
    await tester.enterText(find.byType(EditableText), '상대');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('팀 1'));
    await tester.pumpAndSettle();
    expect(_open, findsOneWidget);

    final router = container.read(routerProvider);
    router.push<void>(AppRoutes.bandOf('3'));
    await tester.pumpAndSettle();
    final menu = find.byTooltip('임선우 관리');
    await tester.scrollUntilVisible(menu, 200);
    await tester.ensureVisible(menu);
    await tester.pumpAndSettle();
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(BandMemberMenuSheet.delegateKey));
    await tester.pumpAndSettle();
    api.reply(_memberships, {
      'bands': [_band(3, leader: false)],
    });
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppDialog),
            matching: find.byType(AppButton),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(menu, findsNothing);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('상대 밴드'), findsOneWidget);
    expect(_open, findsNothing);
    expect(api.requestsTo(_inquire), isEmpty);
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
    await tester.ensureVisible(_open);
    await tester.tap(_open);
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

  testWidgets('공연 참여 밴드에서 문의방을 열고 같은 팀과 공연으로 돌아간다', (tester) async {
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
    await tester.ensureVisible(_open);
    await tester.tap(_open);
    await tester.pumpAndSettle();
    final router = container.read(routerProvider);
    expect(router.state.matchedLocation, AppRoutes.chatRoomOf('3'));
    expect(find.byType(ChatRoomView), findsOneWidget);
    expect(api.requestsTo(_inquire).single.data, {
      'targetBandId': 9001,
      'bandId': 3,
    });
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, AppRoutes.showBandOf('12', '9001'));
    expect(find.byType(ConcertBandProfileView), findsOneWidget);
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, AppRoutes.showOf('12'));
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
      await tester.ensureVisible(_open);
      await tester.tap(_open);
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

  for (final (description, target, memberships, shouldCheckMemberships) in [
    ('서버가 내 밴드로 표시', '4', [_band(5)], false),
    ('없는 프로필', '404', [_band(5)], false),
    ('상대 밴드에 팀원으로 소속', '9001', [_band(5), _band(9001, leader: false)], true),
    ('대표인 밴드 없음', '9001', [_band(5, leader: false)], true),
  ]) {
    testWidgets('일반 프로필에서 $description이면 문의 버튼을 숨긴다', (tester) async {
      final api = ChatApiStub()..reply(_memberships, {'bands': memberships});
      await _mountRoute(tester, api, location: AppRoutes.bandOf(target));
      expect(find.byType(BandProfileView), findsOneWidget);
      expect(_open, findsNothing);
      expect(api.requestsTo(_memberships).isNotEmpty, shouldCheckMemberships);
      expect(api.requestsTo(_inquire), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('개발용 채팅을 선택하면 일반 프로필에서 실제 문의를 열지 않는다', (tester) async {
    final api = ChatApiStub();
    await _mountRoute(
      tester,
      api,
      location: AppRoutes.bandOf('9001'),
      chatFake: true,
    );
    expect(find.byType(BandProfileView), findsOneWidget);
    expect(find.byType(BandProfileInquiryButton), findsNothing);
    expect(api.requestsTo(_memberships), isEmpty);
    expect(api.requestsTo(_inquire), isEmpty);
  });

  testWidgets('일반 밴드 프로필에서 발신 밴드를 선택해 기존 문의방을 열고 돌아온다', (tester) async {
    final api = ChatApiStub()
      ..reply(_memberships, {
        'bands': [_band(5), _band(3)],
      })
      ..reply(_inquire, _room)
      ..reply('GET /api/v1/chat-rooms', {'content': [], 'hasNext': false})
      ..reply('GET /api/v1/chat-rooms/3', {
        ...chatDetailJson(myBandIds: [5, 3]),
        'inquiryStatus': null,
        'recruitPostId': null,
        'concertId': null,
        'concertTitle': null,
        'targetBand': {'bandId': 9001, 'name': '상대 밴드'},
        'inquirerBand': {'bandId': 3, 'name': '내 밴드'},
      })
      ..reply('GET /api/v1/chat-rooms/3/messages', chatPageJson([]));
    final location = AppRoutes.bandOf('9001');
    final container = await _mountRoute(tester, api, location: location);
    await tester.ensureVisible(_open);
    await tester.tap(_open);
    await tester.pumpAndSettle();
    expect(api.requestsTo(_inquire), isEmpty);
    await tester.tap(_sender(3));
    await tester.pump();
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
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(container.read(routerProvider).state.matchedLocation, location);
    expect(find.byType(BandProfileView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
