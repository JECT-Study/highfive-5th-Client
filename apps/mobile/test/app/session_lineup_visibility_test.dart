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
import 'package:highfive/features/lineup/presentation/providers/lineup_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_management_providers.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../helpers/concert_http_adapter.dart';

const _id = 84;
const _path = '/api/v1/concerts/84';
const _child = SizedBox(key: ValueKey('concert_session'));
final _lineupData = {
  'teams': [
    for (final id in [9, 21])
      {
        'band': {
          'bandId': id,
          'name': '팀 $id',
          'profileImageUrl': null,
          'genres': ['ROCK'],
          'memberCount': 3,
        },
        'concertTeamId': id + 100,
        'isHost': id == 9,
        'lineupOrder': null,
        'setlistTotalCount': 0,
        'setlistPreview': [],
      },
  ],
  'emptySlotCount': 2,
};

ProviderContainer _scope(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byKey(_child.key!)));

Matcher _throwsCode(String code) =>
    throwsA(isA<ApiException>().having((error) => error.code, 'code', code));

void main() {
  for (final (flavor, mock) in [
    (Flavor.dev, false),
    (Flavor.prod, false),
    (Flavor.dev, true),
  ]) {
    testWidgets('${flavor.name} 목업=$mock 일반 공연의 라인업은 팀·공연 숨김과 계정 교체를 따른다', (
      tester,
    ) async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
      FlutterSecureStorage.setMockInitialValues({
        SecureStore.accessTokenKey: 'fixture-A',
      });
      setupDi(
        AppEnv(
          flavor: flavor,
          concertMockEnabled: mock,
          apiBaseUrl: 'https://fixture.invalid',
          kakaoNativeAppKey: '',
          googleIosClientId: '',
          googleServerClientId: '',
        ),
      );
      addTearDown(() => getIt.reset());
      final http = ConcertHttpAdapter((request) {
        expect(request.method, 'GET');
        return switch (request.path) {
          '$_path/lineup' => concertResponse(_lineupData),
          _path => concertResponse({
            ...concertData(),
            'myPermissions': {'isHostLeader': true, 'isTeamLeader': true},
          }),
          _ => throw StateError('Unexpected path ${request.path}'),
        };
      });
      final dio = getIt<Dio>()
        ..interceptors.clear()
        ..httpClientAdapter = http;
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

      final accountA = _scope(tester);
      final lineup = accountA.read(lineupRepositoryProvider);
      final management = accountA.read(concertManagementRepositoryProvider);
      await tester.runAsync(() async {
        await management.removeBand(_id, 21);
        final filtered = await lineup.getLineup(_id);
        expect(filtered.teams.map((team) => team.band.bandId), [9]);
        expect(filtered.emptySlotCount, 3);
        final roster = await management.fetchParticipants(_id);
        expect(filtered.emptySlotCount, roster.emptySlotCount);

        final arrived = Completer<void>();
        final resume = Completer<void>();
        dio.interceptors.add(
          InterceptorsWrapper(
            onResponse: (response, handler) async {
              if (response.requestOptions.path == '$_path/lineup' &&
                  !arrived.isCompleted) {
                arrived.complete();
                await resume.future;
              }
              handler.next(response);
            },
          ),
        );
        final lateRead = expectLater(
          lineup.getLineup(_id),
          _throwsCode('CONCERT_001'),
        );
        await arrived.future;
        try {
          await management.deleteConcert(_id);
        } finally {
          resume.complete();
        }
        await lateRead;
        final calls = http.requests.length;
        await expectLater(lineup.getLineup(_id), _throwsCode('CONCERT_001'));
        expect(http.requests, hasLength(calls));
      });
      await accountA
          .read(sessionProvider.notifier)
          .signIn(const Session(accessToken: 'fixture-B'));
      await tester.pumpAndSettle();
      final fresh = _scope(tester).read(lineupRepositoryProvider);
      await tester.runAsync(() async {
        final calls = http.requests.length;
        await expectLater(lineup.getLineup(_id), _throwsCode('AUTH_005'));
        expect(http.requests, hasLength(calls));
        final restored = await fresh.getLineup(_id);
        expect(restored.teams.map((team) => team.band.bandId), [9, 21]);
        expect(restored.emptySlotCount, 2);
      });
    });
  }
}
