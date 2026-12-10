import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/chat_composition.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/core/di/locator.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/models/next_step.dart';
import 'package:highfive/features/auth/presentation/providers/session_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/chat/data/repositories/chat_demo_fixture.dart';
import 'package:highfive/features/chat/data/repositories/chat_repository.dart';
import 'package:highfive/features/chat/data/repositories/fake_chat_store.dart';
import 'package:highfive/features/chat/models/chat_room.dart';
import 'package:highfive/features/chat/presentation/providers/chat_providers.dart';

class _Session extends SessionViewModel {
  @override
  Future<Session?> build() async =>
      const Session(accessToken: 'fake-session-a');
  void replace(Session? value) => state = AsyncData(value);
}

AppEnv _env(Flavor flavor, bool fake) => AppEnv(
  flavor: flavor,
  chatFakeEnabled: fake,
  apiBaseUrl: '',
  kakaoNativeAppKey: '',
  googleIosClientId: '',
  googleServerClientId: '',
);

void main() {
  test('로그인 계정 변경 시 현재 access token의 사용자 ID로 채팅 저장소를 생성한다', () async {
    final owners = <String?>[];
    final store = FakeChatStore(actors: ChatDemoFixture.actors);
    addTearDown(store.dispose);
    getIt.registerFactoryParam<ChatRepository, String?, void>((id, _) {
      owners.add(id);
      return store.bind(ChatDemoFixture.applicant.id);
    });
    addTearDown(() => getIt.unregister<ChatRepository>());
    final scope = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(_env(Flavor.prod, false)),
        sessionProvider.overrideWith(_Session.new),
        sessionExpiryProvider.overrideWithValue(SessionExpiry()),
      ],
    );
    addTearDown(scope.dispose);
    await scope.read(sessionProvider.future);
    final account = scope.read(sessionProvider.notifier) as _Session;
    String token(String type, String subject) {
      final body = base64Url
          .encode(utf8.encode(jsonEncode({'type': type, 'sub': subject})))
          .replaceAll('=', '');
      return 'header.$body.signature';
    }

    for (final access in [
      token('ACCESS', '17'),
      token('ACCESS', '42'),
      token('REFRESH', '7'),
      'opaque',
    ]) {
      account.replace(Session(accessToken: access));
      expect(scope.read(chatRemoteRepositoryProvider), isNotNull);
    }
    expect(owners, ['17', '42', null, null]);
  });

  test('서버 만료 신호를 받으면 세션 삭제 완료 전 채팅을 차단한다', () async {
    final expiry = SessionExpiry();
    final container = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(_env(Flavor.dev, true)),
        sessionProvider.overrideWith(_Session.new),
        sessionExpiryProvider.overrideWithValue(expiry),
      ],
    );
    addTearDown(container.dispose);
    await container.read(sessionProvider.future);
    final old = container.read(chatDemoRepositoryProvider)!;
    final room = await old.openInquiry(ChatDemoFixture.target);
    final delivered = expiry.stream.first;
    expiry.notify('AUTH_003');
    await delivered;
    expect(container.read(sessionProvider).value, isNotNull);
    await expectLater(old.send(room.id, 'late'), throwsA(isA<ChatException>()));
    expect(container.read(chatDemoRepositoryProvider), isNull);
  });
  for (final step in [NextStep.home, NextStep.profile, NextStep.bandStart]) {
    test('$step 인증된 앱 진입 단계에서만 독립 fake 신원을 제공한다', () async {
      final container = ProviderContainer(
        overrides: [
          appEnvProvider.overrideWithValue(_env(Flavor.dev, true)),
          sessionProvider.overrideWith(_Session.new),
          sessionExpiryProvider.overrideWithValue(SessionExpiry()),
        ],
      );
      addTearDown(container.dispose);
      await container.read(sessionProvider.future);
      (container.read(sessionProvider.notifier) as _Session).replace(
        Session(accessToken: 'fake', nextStep: step),
      );
      expect(
        container.read(chatDemoRepositoryProvider)!.actor.id,
        'fake-applicant-leader',
      );
    });
  }

  test('로그아웃 시작 경계에서 서버 완료 전 이전 핸들을 차단한다', () async {
    final container = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(_env(Flavor.dev, true)),
        sessionProvider.overrideWith(_Session.new),
        sessionExpiryProvider.overrideWithValue(SessionExpiry()),
      ],
    );
    addTearDown(container.dispose);
    await container.read(sessionProvider.future);
    final old = container.read(chatDemoRepositoryProvider)!;
    final room = await old.openInquiry(ChatDemoFixture.target);
    container.read(chatSessionGateProvider.notifier).close();
    expect(container.read(sessionProvider).value, isNotNull);
    await expectLater(old.send(room.id, 'late'), throwsA(isA<ChatException>()));
    expect(container.read(chatDemoRepositoryProvider), isNull);
  });
  for (final (flavor, enabled) in [
    (Flavor.dev, false),
    (Flavor.prod, false),
    (Flavor.prod, true),
  ]) {
    test('$flavor/$enabled 기본 운영 연결은 fake를 노출하지 않는다', () async {
      final container = ProviderContainer(
        overrides: [
          appEnvProvider.overrideWithValue(_env(flavor, enabled)),
          sessionProvider.overrideWith(_Session.new),
          sessionExpiryProvider.overrideWithValue(SessionExpiry()),
        ],
      );
      addTearDown(container.dispose);
      await container.read(sessionProvider.future);
      expect(container.read(chatDemoRepositoryProvider), isNull);
    });
  }

  test('로그아웃 시 읽기 전용 소비자가 없어도 보관된 핸들은 즉시 거부한다', () async {
    final container = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(_env(Flavor.dev, true)),
        sessionProvider.overrideWith(_Session.new),
        sessionExpiryProvider.overrideWithValue(SessionExpiry()),
      ],
    );
    addTearDown(container.dispose);
    await container.read(sessionProvider.future);
    final old = container.read(chatDemoRepositoryProvider)!;
    final room = await old.openInquiry(ChatDemoFixture.target);
    (container.read(sessionProvider.notifier) as _Session).replace(null);
    await expectLater(old.send(room.id, 'late'), throwsA(isA<ChatException>()));
    expect(container.read(chatDemoRepositoryProvider), isNull);
  });

  test('계정 전환은 이전 저장소를 폐기하고 새 세션에 방을 남기지 않는다', () async {
    final container = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(_env(Flavor.dev, true)),
        sessionProvider.overrideWith(_Session.new),
        sessionExpiryProvider.overrideWithValue(SessionExpiry()),
      ],
    );
    addTearDown(container.dispose);
    await container.read(sessionProvider.future);
    final old = container.read(chatDemoRepositoryProvider)!;
    final room = await old.openInquiry(ChatDemoFixture.target);
    (container.read(sessionProvider.notifier) as _Session).replace(
      const Session(accessToken: 'fake-session-b'),
    );
    await expectLater(old.send(room.id, 'late'), throwsA(isA<ChatException>()));
    expect(
      await container.read(chatDemoRepositoryProvider)!.rooms().first,
      isEmpty,
    );
  });

  test('fake 역할 전환은 같은 방을 유지하며 이전 actor 핸들은 거부한다', () async {
    final container = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(_env(Flavor.dev, true)),
        sessionProvider.overrideWith(_Session.new),
        sessionExpiryProvider.overrideWithValue(SessionExpiry()),
      ],
    );
    addTearDown(container.dispose);
    await container.read(sessionProvider.future);
    final applicant = container.read(chatDemoRepositoryProvider)!;
    final room = await applicant.openInquiry(ChatDemoFixture.target);
    await applicant.send(room.id, 'applicant');
    container
        .read(chatDemoActorProvider.notifier)
        .select(ChatDemoFixture.host.id);
    await expectLater(
      applicant.send(room.id, 'late'),
      throwsA(isA<ChatException>()),
    );
    final host = container.read(chatDemoRepositoryProvider)!;
    expect(
      (await host.watchRoom(room.id).first).messages.single.text,
      'applicant',
    );
    expect(host.actor.id, 'fake-host-leader');
  });

  group('기본 실서버 연결', () {
    /// 실서버 저장소 자리에 넣는 네트워크 없는 저장소. 만든 순서대로 기록한다.
    late List<FakeChatRepository> created;

    ProviderContainer container(
      Flavor flavor,
      bool fake, {
      FakeBandProfileRepository? bandProfiles,
    }) {
      created = [];
      final container = ProviderContainer(
        overrides: [
          if (bandProfiles != null)
            bandProfileRepositoryProvider.overrideWithValue(bandProfiles),
          appEnvProvider.overrideWithValue(_env(flavor, fake)),
          sessionProvider.overrideWith(_Session.new),
          sessionExpiryProvider.overrideWithValue(SessionExpiry()),
          chatRepositoryFactoryProvider.overrideWithValue(() {
            final repository = FakeChatStore(actors: ChatDemoFixture.actors)
                .bind(ChatDemoFixture.applicant.id);
            created.add(repository);
            return repository;
          }),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    for (final demoEnabled in [false, true]) {
      testWidgets('공연 채팅은 실서버 모드에서만 요청한 밴드의 팀원을 연결한다 (demo=$demoEnabled)', (
        tester,
      ) async {
        const band = BandProfile(
          bandId: 7,
          name: '공연 밴드',
          isMyBand: false,
          members: [
            BandMember(userId: 9, nickname: '연주자', isLeader: false),
            BandMember(userId: 11, nickname: '대표', isLeader: true),
          ],
        );
        final scope = container(
          Flavor.dev,
          demoEnabled,
          bandProfiles: FakeBandProfileRepository(profiles: {7: band, 8: band}),
        );
        await scope.read(sessionProvider.future);
        late ProviderContainer roomScope;
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: scope,
            child: ChatComposition(
              builder: (context, _, _) {
                roomScope = ProviderScope.containerOf(context, listen: false);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        if (demoEnabled) {
          expect(roomScope.read(chatBandMembersLoaderProvider), isNull);
          return;
        }
        final members = await roomScope.read(
          chatBandMembersProvider('7').future,
        );
        expect(
          members.map(
            (actor) => (actor.id, actor.teamId, actor.name, actor.role),
          ),
          [
            ('9', '7', '연주자', ChatRole.member),
            ('11', '7', '대표', ChatRole.leader),
          ],
        );
        // 요청한 밴드와 다른 프로필 또는 없는 밴드는 빈 명단으로 표시할 수 없다.
        for (final bandId in ['8', '99']) {
          await expectLater(
            roomScope.read(chatBandMembersProvider(bandId).future),
            throwsA(
              isA<ChatException>().having(
                (error) => error.reason,
                'reason',
                ChatFailure.bandMissing,
              ),
            ),
          );
        }
      });
    }

    Matcher sessionEnded() => throwsA(
      isA<ChatException>().having(
        (error) => error.reason,
        'reason',
        ChatFailure.sessionEnded,
      ),
    );

    for (final (flavor, fake) in [
      (Flavor.dev, false),
      (Flavor.prod, false),
      (Flavor.prod, true),
    ]) {
      test('$flavor/$fake 로그인 세션에 실서버 저장소 하나를 주입한다', () async {
        final scope = container(flavor, fake);
        await scope.read(sessionProvider.future);

        final repository = scope.read(appChatRepositoryProvider);

        expect(repository, same(created.single));
        expect(scope.read(appChatRepositoryProvider), same(repository));
        expect(scope.read(chatDemoRepositoryProvider), isNull);
      });
    }

    test('dev fake를 켜면 실서버 저장소를 만들지 않는다', () async {
      final scope = container(Flavor.dev, true);
      await scope.read(sessionProvider.future);

      expect(
        scope.read(appChatRepositoryProvider),
        same(scope.read(chatDemoRepositoryProvider)),
      );
      expect(created, isEmpty);
    });

    for (final session in [
      null,
      const Session(accessToken: 'a', nextStep: NextStep.terms),
    ]) {
      test('로그인 전·약관 동의 전(${session?.nextStep})에는 저장소를 만들지 않는다', () async {
        final scope = container(Flavor.prod, false);
        await scope.read(sessionProvider.future);
        (scope.read(sessionProvider.notifier) as _Session).replace(session);

        expect(scope.read(appChatRepositoryProvider), isNull);
        expect(created, isEmpty);
      });
    }

    test('로그아웃하면 화면이 없어도 이전 세션의 저장소를 바로 폐기한다', () async {
      final scope = container(Flavor.prod, false);
      await scope.read(sessionProvider.future);
      final old = scope.read(appChatRepositoryProvider)!;

      (scope.read(sessionProvider.notifier) as _Session).replace(null);

      expect(() => old.roleRevision, sessionEnded());
      expect(scope.read(appChatRepositoryProvider), isNull);
    });

    test('계정을 바꾸면 이전 저장소를 폐기하고 새 세션의 저장소를 만든다', () async {
      final scope = container(Flavor.prod, false);
      await scope.read(sessionProvider.future);
      final old = scope.read(appChatRepositoryProvider)!;

      (scope.read(sessionProvider.notifier) as _Session).replace(
        const Session(accessToken: 'fake-session-b'),
      );

      expect(() => old.roleRevision, sessionEnded());
      final fresh = scope.read(appChatRepositoryProvider)!;
      expect(fresh, isNot(same(old)));
      expect(fresh.roleRevision, 0);
      expect(created, hasLength(2));
    });

    test('로그아웃 시작과 서버 만료 신호에서 세션 삭제를 기다리지 않고 폐기한다', () async {
      final expiry = SessionExpiry();
      final scope = ProviderContainer(
        overrides: [
          appEnvProvider.overrideWithValue(_env(Flavor.prod, false)),
          sessionProvider.overrideWith(_Session.new),
          sessionExpiryProvider.overrideWithValue(expiry),
          chatRepositoryFactoryProvider.overrideWithValue(
            () =>
                FakeChatStore(actors: ChatDemoFixture.actors)
                    .bind(ChatDemoFixture.applicant.id),
          ),
        ],
      );
      addTearDown(scope.dispose);
      await scope.read(sessionProvider.future);
      final old = scope.read(appChatRepositoryProvider)!;

      final delivered = expiry.stream.first;
      expiry.notify('AUTH_003');
      await delivered;

      expect(scope.read(sessionProvider).value, isNotNull);
      expect(() => old.roleRevision, sessionEnded());
      expect(scope.read(appChatRepositoryProvider), isNull);
    });
  });
}
