import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/concert_session_scope.dart';
import 'package:highfive/app/di.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/core/di/locator.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/core/storage/secure_store.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_my_concerts_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/data/repositories/my_concerts_repository.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_management_providers.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/features/performances/presentation/providers/my_concerts_providers.dart';
import 'package:highfive/features/performances/presentation/view_models/my_concerts_view_model.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../features/chat/data/chat_api_stub.dart';
import '../helpers/concert_http_adapter.dart';

class _DelayedConcertRepository extends FakeConcertRepository {
  _DelayedConcertRepository(this.response);

  final Completer<ConcertDetail> response;

  @override
  Future<ConcertDetail> fetchDetail(int concertId) =>
      concertId == 12 ? response.future : super.fetchDetail(concertId);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
  });
  tearDown(() => getIt.reset());

  test('공연장 없는 카드는 공통 지역 이름을 사용하고 다음 조회에서도 재사용한다', () async {
    setupDi(AppEnv.forFlavorName('dev'));
    final http = ConcertHttpAdapter((request) {
      if (request.path == '/api/v1/codes') {
        expect(request.queryParameters, {'types': 'REGION'});
        return concertResponse({
          'REGION': [
            {'code': 'BUSAN', 'name': '부산'},
          ],
        });
      }
      return concertResponse({
        'page': 1,
        'hasNext': false,
        'content': [
          {
            'concertId': 21,
            'title': '여름 공연',
            'status': 'PREPARING',
            'isHost': true,
            'region': 'BUSAN',
          },
        ],
      });
    });
    final dio = getIt<Dio>()..httpClientAdapter = http;
    addTearDown(() => dio.close(force: true));
    final repository = getIt<MyConcertsRepository>();
    for (final type in MyConcertType.values) {
      final page = await repository.fetchPage(type, page: 1);
      expect(page.items.single.area, '부산');
    }
    expect(http.requests.where((r) => r.path == '/api/v1/codes'), hasLength(1));
  });

  for (final flavor in Flavor.values) {
    test('${flavor.name} 기본 목록은 공연 상세 요청 없이 종류별 목록 API로 조회한다', () async {
      setupDi(AppEnv.forFlavorName(flavor.name));
      final container = ProviderContainer(
        overrides: [
          concertRepositoryProvider.overrideWith(
            (_) => throw StateError('상세 조회 금지'),
          ),
        ],
      );
      addTearDown(container.dispose);
      final http = ConcertHttpAdapter(
        (_) => concertResponse({
          'content': [],
          'page': 1,
          'size': 10,
          'hasNext': false,
          'totalPages': 0,
          'totalElements': 0,
        }),
      );
      final dio = getIt<Dio>()..httpClientAdapter = http;
      addTearDown(() => dio.close(force: true));
      final repository = container.read(myConcertsRepositoryProvider);
      for (final type in MyConcertType.values) {
        final page = await repository.fetchPage(type, page: 1);
        expect(page.items, isEmpty);
        expect(page.hasNext, isFalse);
      }
      expect(
        [
          for (final req in http.requests)
            (req.method, req.path, req.queryParameters['type']),
        ],
        [
          ('GET', '/api/v1/users/me/concerts', 'ONGOING'),
          ('GET', '/api/v1/users/me/concerts', 'PAST'),
        ],
      );
    });

    test('${flavor.name} 미리보기 카드마다 같은 ID의 공연 상세와 참여 밴드가 열린다', () async {
      final details = FakeConcertRepository(
        concerts: FakeMyConcertsRepository.samples,
      );
      final container = ProviderContainer(
        overrides: [
          concertRepositoryProvider.overrideWithValue(details),
          concertParticipantsRepositoryProvider.overrideWithValue(
            FakeConcertParticipantsRepository(
              participants: FakeMyConcertsRepository.participantSamples,
            ),
          ),
          myConcertsRepositoryProvider.overrideWithValue(
            FakeMyConcertsRepository(details),
          ),
        ],
      );
      addTearDown(container.dispose);

      final repository = container.read(myConcertsRepositoryProvider);
      final concerts = [
        for (final type in MyConcertType.values)
          ...(await repository.fetchPage(type, page: 1)).items,
      ];

      expect(concerts, isNotEmpty);
      for (final concert in concerts) {
        final id = concert.concertId;
        // autoDispose 조회라 결과를 받을 때까지 구독해 둔다.
        final subscriptions = [
          container.listen(concertDetailProvider(id), (_, _) {}),
          container.listen(concertParticipantsProvider(id), (_, _) {}),
        ];
        addTearDown(() {
          for (final subscription in subscriptions) {
            subscription.close();
          }
        });

        final detail = await container.read(concertDetailProvider(id).future);
        final participants = await container.read(
          concertParticipantsProvider(id).future,
        );

        expect(detail.title, concert.title);
        expect(
          participants.teams.singleWhere((band) => band.isHost).bandId,
          detail.hostBandId,
          reason: '$id',
        );
        expect(
          participants.teams.map((band) => band.bandId),
          containsAll(detail.myBandIds),
          reason: '$id',
        );
        expect(
          participants.teams.where((band) => !band.isHost).length,
          detail.recruitment!.joinedTeamCount,
          reason: '$id',
        );
      }
    });
  }

  testWidgets('삭제 성공 뒤 늦은 페이지에서도 공연을 제외하고 새 계정은 서버 목록을 읽는다', (tester) async {
    setupDi(AppEnv.forFlavorName('dev'));
    FlutterSecureStorage.setMockInitialValues({
      SecureStore.accessTokenKey: 'fixture-A',
    });
    const listPath = 'GET /api/v1/users/me/concerts';
    const detailPath = 'GET /api/v1/concerts/84';
    Map<String, Object?> page(
      int id, {
      required bool hasNext,
      int number = 1,
    }) => {
      'page': number,
      'content': [
        {
          'concertId': id,
          'title': '공연 $id',
          'status': 'PREPARING',
          'isHost': true,
        },
      ],
      'hasNext': hasNext,
    };
    final http = ChatApiStub()
      ..reply('DELETE /api/v1/concerts/84', {})
      ..reply(detailPath, {
        ...concertData(),
        'myPermissions': {'isHostLeader': true, 'isTeamLeader': true},
      })
      ..reply(listPath, page(84, hasNext: true));
    final dio = getIt<Dio>()..httpClientAdapter = http;
    addTearDown(() => dio.close(force: true));
    const child = SizedBox(key: ValueKey('myConcertsSessionChild'));
    await tester.pumpWidget(
      ProviderScope(
        child: Theme(
          data: AppTheme.light,
          child: const ConcertSessionScope(child: child),
        ),
      ),
    );
    final root = ProviderScope.containerOf(
      tester.element(find.byType(ConcertSessionScope)),
    );
    await root.read(sessionProvider.future);
    await tester.pumpAndSettle();
    ProviderContainer scope() =>
        ProviderScope.containerOf(tester.element(find.byKey(child.key!)));
    final sessionA = scope();
    final listA = sessionA.read(myConcertsRepositoryProvider);
    const type = MyConcertType.ongoing;
    Future<T> settle<T>(Future<T> request) async {
      await tester.pumpAndSettle();
      return request;
    }

    await settle(
      sessionA.read(concertManagementRepositoryProvider).deleteConcert(84),
    );
    final first = await settle(listA.fetchPage(type, page: 1));
    expect(first.items, isEmpty);
    expect(first.hasNext, isTrue);
    http.reply(listPath, page(85, hasNext: false, number: 2));
    final second = await settle(listA.fetchPage(type, page: 2));
    expect(second.items.single.concertId, 85);
    expect(second.hasNext, isFalse);

    // 목록 응답을 기다리는 중 계정이 바뀌어도 기존 세션의 카드가 돌아오지 않는다.
    final requested = Completer<void>();
    final delayed = http.hold(listPath, requested: requested);
    final pending = listA
        .fetchPage(type, page: 1)
        .then<Object>((v) => v, onError: (Object e) => e);
    await settle(requested.future);
    await root
        .read(sessionProvider.notifier)
        .signIn(const Session(accessToken: 'fixture-B'));
    await tester.pumpAndSettle();
    delayed.complete(page(84, hasNext: true));
    expect(await settle(pending), isA<AppException>());
    await expectLater(
      listA.fetchPage(type, page: 1),
      throwsA(isA<ApiException>()),
    );
    http.reply(listPath, page(86, hasNext: true));
    final afterLogin = await settle(
      scope().read(myConcertsRepositoryProvider).fetchPage(type, page: 1),
    );
    expect(afterLogin.items.single.concertId, 86);
    expect(http.requestsTo('DELETE /api/v1/concerts/84'), hasLength(1));
    // 상세 조회 1회는 숨김 명령의 권한 확인이다. 목록은 공연별 추가 요청 없이 동작한다.
    expect(http.requestsTo(detailPath), hasLength(1));
    expect(http.requestsTo(listPath).map((r) => r.queryParameters['page']), [
      1,
      2,
      1,
      1,
    ]);
  });

  test('계정 스코프를 바꾸면 새 상세 저장소로 목록을 읽고 이전 계정의 늦은 응답을 버린다', () async {
    setupDi(AppEnv.forFlavorName('dev'));
    final root = ProviderContainer(
      overrides: [
        myConcertsClockProvider.overrideWithValue(() => DateTime(2026, 11, 28)),
      ],
    );
    addTearDown(root.dispose);
    final ongoing = myConcertsViewModelProvider(MyConcertType.ongoing);
    final pending = Completer<ConcertDetail>();
    final accountA = ProviderContainer(
      parent: root,
      overrides: [
        myConcertsRepositoryProvider.overrideWith(
          (ref) => FakeMyConcertsRepository(
            ref.watch(concertRepositoryProvider),
            clock: ref.watch(myConcertsClockProvider),
          ),
        ),
        concertRepositoryProvider.overrideWithValue(
          _DelayedConcertRepository(pending),
        ),
      ],
    );
    accountA.listen(ongoing, (_, _) {});
    expect(accountA.read(ongoing).isLoading, isTrue);
    accountA.dispose();

    final accountB = ProviderContainer(
      parent: root,
      overrides: [
        myConcertsRepositoryProvider.overrideWith(
          (ref) => FakeMyConcertsRepository(
            ref.watch(concertRepositoryProvider),
            clock: ref.watch(myConcertsClockProvider),
          ),
        ),
        concertRepositoryProvider.overrideWithValue(
          FakeConcertRepository(
            concerts: [
              FakeMyConcertsRepository.samples
                  .singleWhere((concert) => concert.concertId == 990002)
                  .copyWith(title: '계정 B 공연'),
            ],
          ),
        ),
      ],
    );
    addTearDown(accountB.dispose);
    final subscription = accountB.listen(ongoing, (_, _) {});
    addTearDown(subscription.close);
    final state = await accountB.read(ongoing.future);

    expect(state.items.map((concert) => concert.concertId), [990002]);
    pending.complete(FakeConcertRepository.sample.copyWith(title: '계정 A 공연'));
    await pending.future;
    await accountB.pump();

    expect(
      accountB
          .read(ongoing)
          .requireValue
          .items
          .map((concert) => (concert.concertId, concert.title)),
      [(990002, '계정 B 공연')],
    );
  });
}
