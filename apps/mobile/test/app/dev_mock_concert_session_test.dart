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
import 'package:highfive/features/lineup/presentation/providers/lineup_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/performances/data/repositories/my_concerts_repository.dart';
import 'package:highfive/features/performances/models/my_concert.dart';
import 'package:highfive/features/performances/data/repositories/dev_mock_concert_repository.dart';
import 'package:highfive/features/performances/models/concert_edit_failure.dart';
import 'package:highfive/features/performances/models/concert_edit_form.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_edit_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_management_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_recruit_post_providers.dart';
import 'package:highfive/features/performances/presentation/providers/my_concerts_providers.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_list_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_draft.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../helpers/concert_http_adapter.dart';

const _id = DevMockConcertRepository.mockConcertId;
const _child = SizedBox(key: ValueKey('session-child'));
final _draft = RecruitPostDraft(
  careerLevel: RecruitCareerLevel.any,
  teamTypes: const {RecruitTeamType.anyone},
  deadline: DateTime(2027, 3, 1),
  description: '연습',
);

ProviderContainer _scope(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byKey(_child.key!)));

Future<void> _open(WidgetTester tester, ConcertHttpAdapter http) async {
  final dio = getIt<Dio>()..httpClientAdapter = http;
  addTearDown(() => dio.close(force: true));
  await tester.pumpWidget(
    ProviderScope(
      child: Theme(
        data: AppTheme.light,
        child: const ConcertSessionScope(child: _child),
      ),
    ),
  );
  final root = ProviderScope.containerOf(
    tester.element(find.byType(ConcertSessionScope)),
  );
  await root.read(sessionProvider.future);
  await tester.pumpAndSettle();
}

// 고정 날짜의 개발 예시는 시간이 흐르면 공연 이력으로 옮겨간다.
Future<List<MyConcert>> _listedConcerts(
  MyConcertsRepository repository,
) async => [
  for (final type in MyConcertType.values)
    ...(await repository.fetchPage(type, page: 1)).items,
];

void main() {
  late ConcertHttpAdapter http;

  setUp(() {
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
    FlutterSecureStorage.setMockInitialValues({
      SecureStore.accessTokenKey: 'fixture-A',
    });
    setupDi(
      const AppEnv(
        flavor: Flavor.dev,
        concertMockEnabled: true,
        apiBaseUrl: 'https://fixture.invalid',
        kakaoNativeAppKey: '',
        googleIosClientId: '',
        googleServerClientId: '',
      ),
    );
    http = ConcertHttpAdapter(
      (request) =>
          concertResponse(request.method == 'GET' ? concertData() : {}),
    );
    addTearDown(() => getIt.reset());
  });

  testWidgets('목업 공연의 수정과 공고는 상세·목록에 함께 반영되고 일반 ID만 HTTP로 보낸다', (tester) async {
    await _open(tester, http);
    final scope = _scope(tester);
    final details = scope.read(concertRepositoryProvider);
    final edits = scope.read(concertEditRepositoryProvider);
    final list = scope.read(myConcertsRepositoryProvider);
    expect(
      scope.read(recruitPostListRepositoryProvider),
      isA<RemoteRecruitPostListRepository>(),
    );

    await tester.runAsync(() async {
      final before = await details.fetchDetail(_id);
      final roster = await scope
          .read(concertParticipantsRepositoryProvider)
          .fetchParticipants(_id);
      expect(
        roster.teams.where((team) => team.isHost).single.bandId,
        before.hostBandId,
      );
      expect(roster.teams, hasLength(3));
      expect(roster.emptySlotCount, 1);
      final postId = await scope
          .read(recruitPostRepositoryProvider)
          .create(_id, _draft);
      expect(postId, isNegative);
      final form = ConcertEditForm(before)
        ..title = '변경한 공연'
        ..recruitTeamCount = 5;
      await edits.update(_id, form.toUpdate());
      expect(http.requests, isEmpty);
      final after = await scope
          .read(recruitPostConcertRepositoryProvider)
          .fetchDetail(_id);
      expect(after.title, form.title);
      expect(after.version, before.version + 1);
      expect(after.recruitment?.recruitPostId, postId);
      expect(after.recruitment?.recruitTeamCount, 5);
      expect((await _listedConcerts(list)).single.title, form.title);
      await scope.read(concertRecruitPostRepositoryProvider).close(postId);
      expect((await details.fetchDetail(_id)).title, form.title);
      expect(
        (await scope.read(recruitPostRepositoryProvider).fetchEditable(postId))
            .closed,
        isTrue,
      );
      await expectLater(
        edits.update(_id, form.toUpdate()),
        throwsA(
          isA<ConcertEditFailure>().having(
            (e) => e.reason,
            'reason',
            ConcertEditFailureReason.conflict,
          ),
        ),
      );
      expect(http.requests, isEmpty);
    });
    final remoteRequests = () async {
      final ordinary = await details.fetchDetail(84);
      await edits.update(84, ConcertEditForm(ordinary).toUpdate());
      await scope.read(recruitPostRepositoryProvider).close(990101);
    }();
    await tester.pump(Duration.zero);
    await remoteRequests;
    expect(http.requests.map((r) => (r.method, r.path)), [
      ('GET', '/api/v1/concerts/84'),
      ('PUT', '/api/v1/concerts/84'),
      ('POST', '/api/v1/recruit-posts/990101/close'),
    ]);
  });

  testWidgets('참여 팀·공연을 숨기면 같은 로그인 세션의 라인업·셋리스트에도 반영한다', (tester) async {
    await _open(tester, http);
    final scope = _scope(tester);
    final lineup = scope.read(lineupRepositoryProvider);
    final management = scope.read(concertManagementRepositoryProvider);
    final before = await lineup.getLineup(_id);
    final removed = before.teams.firstWhere((team) => !team.isHost).band.bandId;
    await management.removeBand(_id, removed);
    final remaining = await lineup.getLineup(_id);
    final roster = await management.fetchParticipants(_id);
    expect(
      remaining.teams.map((team) => team.band.bandId),
      roster.teams.map((team) => team.bandId),
    );
    expect(
      remaining.teams.map((team) => team.band.bandId),
      isNot(contains(removed)),
    );
    expect(remaining.emptySlotCount, before.emptySlotCount + 1);
    expect(roster.emptySlotCount, remaining.emptySlotCount);
    expect(lineup.supportsEditing(_id, bandId: removed), isFalse);
    await expectLater(
      lineup.getSetlist(_id, removed),
      throwsA(isA<ApiException>()),
    );
    await management.deleteConcert(_id);
    expect(lineup.supportsEditing(_id), isFalse);
    await expectLater(
      lineup.getLineup(_id),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'CONCERT_001')),
    );
    await expectLater(
      lineup.saveSetlist(_id, 3, []),
      throwsA(isA<ApiException>()),
    );
    await scope
        .read(sessionProvider.notifier)
        .signIn(const Session(accessToken: 'fixture-B'));
    await tester.pumpAndSettle();
    await expectLater(
      lineup.getLineup(84),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'AUTH_005')),
    );
    final fresh = _scope(tester).read(lineupRepositoryProvider);
    expect((await fresh.getLineup(_id)).teams.length, before.teams.length);
    expect(http.requests, isEmpty);
  });

  testWidgets('목업 공연 삭제 후 목록에서 빠지고 공연·공고 양쪽의 상세가 404가 된다', (tester) async {
    await _open(tester, http);
    final scope = _scope(tester);
    final list = scope.read(myConcertsRepositoryProvider);
    expect((await _listedConcerts(list)).single.concertId, _id);
    await scope.read(concertManagementRepositoryProvider).deleteConcert(_id);

    expect(await _listedConcerts(list), isEmpty);
    for (final repository in [
      scope.read(concertRepositoryProvider),
      scope.read(recruitPostConcertRepositoryProvider),
    ]) {
      await expectLater(
        repository.fetchDetail(_id),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 404)),
      );
    }
    expect(http.requests, isEmpty);
  });

  testWidgets('계정 교체 뒤 이전 공연·공고가 초기화되고 예전 공고 ID와 저장소는 서버로 보내지 않는다', (
    tester,
  ) async {
    await _open(tester, http);
    final accountA = _scope(tester);
    final postsA = accountA.read(recruitPostRepositoryProvider);
    final editsA = accountA.read(concertEditRepositoryProvider);
    final managementA = accountA.read(concertManagementRepositoryProvider);
    final before = await managementA.fetchDetail(_id);
    final form = ConcertEditForm(before)..title = 'A에서 수정한 제목';
    await editsA.update(_id, form.toUpdate());
    final oldId = (await tester.runAsync(() => postsA.create(_id, _draft)))!;
    await managementA.deleteConcert(_id);

    await accountA
        .read(sessionProvider.notifier)
        .signIn(const Session(accessToken: 'fixture-B'));
    await tester.pumpAndSettle();
    final accountB = _scope(tester);
    final restored = await accountB
        .read(concertRepositoryProvider)
        .fetchDetail(_id);
    expect(restored, before);
    final postsB = accountB.read(recruitPostRepositoryProvider);
    await tester.runAsync(() async {
      final newId = await postsB.create(_id, _draft);
      expect(newId, isNot(oldId));
      await expectLater(
        postsB.delete(oldId),
        throwsA(
          isA<RecruitPostFailure>().having(
            (e) => e.reason,
            'reason',
            RecruitPostFailureReason.postMissing,
          ),
        ),
      );
      expect((await postsB.fetchEditable(newId)).recruitPostId, newId);
    });
    await expectLater(
      postsA.close(15),
      throwsA(
        isA<RecruitPostFailure>().having(
          (e) => e.reason,
          'reason',
          RecruitPostFailureReason.forbidden,
        ),
      ),
    );
    await expectLater(
      editsA.update(84, form.toUpdate()),
      throwsA(
        isA<ConcertEditFailure>().having(
          (e) => e.reason,
          'reason',
          ConcertEditFailureReason.forbidden,
        ),
      ),
    );
    await expectLater(
      managementA.deleteConcert(84),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
    );
    expect(http.requests, isEmpty);
  });

  testWidgets('계정 교체 후 이전 계정에서 늦게 끝난 공고 작성이 새 계정에 반영되지 않는다', (tester) async {
    await _open(tester, http);
    final accountA = _scope(tester);
    final postsA = accountA.read(recruitPostRepositoryProvider);
    late Future<Object> pending;
    await tester.runAsync(() async {
      // 실제 지연 요청을 시작한 뒤 반환한다. 대기는 계정 교체 후 해당 Future로 한다.
      pending = postsA
          .create(_id, _draft)
          .then<Object>((id) => id, onError: (Object error) => error);
    });
    await accountA
        .read(sessionProvider.notifier)
        .signIn(const Session(accessToken: 'fixture-B'));
    await tester.pumpAndSettle();
    final accountB = _scope(tester);
    expect(accountB, isNot(same(accountA)));
    final result = await tester.runAsync(() => pending);
    expect(
      result,
      isA<RecruitPostFailure>().having(
        (e) => e.reason,
        'reason',
        RecruitPostFailureReason.forbidden,
      ),
    );
    final fresh = await accountB
        .read(concertRepositoryProvider)
        .fetchDetail(_id);
    expect(fresh.recruitment, isNull);
    expect(
      await tester.runAsync(
        () => accountB.read(recruitPostRepositoryProvider).create(_id, _draft),
      ),
      isA<int>(),
    );
    expect(http.requests, isEmpty);
  });
}
