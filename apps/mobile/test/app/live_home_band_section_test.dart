import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/live_home_band_section.dart';
import 'package:highfive/core/sdk/share_sheet.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/features/bands/data/repositories/band_profile_repository.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/home/home_team_profile.dart';

class _Session extends SessionViewModel {
  @override
  Future<Session?> build() async => const Session(accessToken: 'test');

  void change(Session? session) => state = AsyncData(session);
}

class _Share extends ShareSheet {
  final sent = <String>[];

  @override
  Future<void> shareText(String text, {Rect? origin}) async => sent.add(text);
}

class _Bands extends FakeBandProfileRepository {
  final requested = <int>[];
  var lists = 0;
  var ids = [3];
  Future<BandInvite?> Function(int)? load;

  @override
  Future<List<MyBand>> fetchMyBands() async {
    lists++;
    return [
      for (final id in ids)
        (bandId: id, name: 'team $id', profileImageUrl: null),
    ];
  }

  @override
  Future<BandInvite?> fetchInvite(int bandId) {
    requested.add(bandId);
    return load?.call(bandId) ?? super.fetchInvite(bandId);
  }
}

Future<ProviderContainer> _mount(
  WidgetTester tester,
  _Bands repository, {
  _Share? share,
  ValueNotifier<bool>? visible,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(375, 812);
  addTearDown(tester.view.reset);
  final active = visible ?? ValueNotifier(true);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(_Session.new),
        bandProfileRepositoryProvider.overrideWithValue(repository),
        shareSheetProvider.overrideWithValue(share ?? _Share()),
        bandInviteUriProvider.overrideWithValue(
          (code) => Uri.https('example.org', '/join/$code'),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.appDefault,
        home: Scaffold(
          body: ListView(
            children: [
              ValueListenableBuilder(
                valueListenable: active,
                builder: (_, value, _) => LiveHomeBandSection(isActive: value),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
}

HomeTeamProfile _card(WidgetTester tester) =>
    tester.widget(find.byType(HomeTeamProfile));

void main() {
  testWidgets('소속 팀의 실제 인원과 코드를 표시하고 기존 초대 링크로 공유한다', (tester) async {
    final share = _Share();
    final repository = _Bands()..ids = [3, 3, 9001];
    await _mount(tester, repository, share: share);
    final profile = FakeBandProfileRepository.devProfiles[3]!;
    expect(_card(tester).code, profile.inviteCode);
    expect(
      _card(tester).memberLabel,
      contains(profile.members.length.toString()),
    );
    expect(repository.requested, [3]);
    expect(
      tester.getTopLeft(find.byType(HomeTeamProfile)),
      const Offset(20, 28),
    );
    await tester.tap(find.byType(AppButton));
    expect(
      share.sent.single,
      contains('https://example.org/join/${profile.inviteCode}'),
    );
    expect(share.sent.single, contains(_card(tester).name));
  });

  testWidgets('여러 팀은 한 팀씩 읽고 거절·실패한 팀을 제외한 나머지의 초대를 유지한다', (tester) async {
    final held = Completer<BandInvite?>();
    final repository = _Bands()
      ..ids = [3, 4, 5, 6]
      ..load = (id) async => switch (id) {
        3 => await held.future,
        4 => null,
        5 => throw const BandFailure(BandFailureReason.network),
        _ => (code: 'LAST', memberCount: 2),
      };
    await _mount(tester, repository);
    expect(repository.requested, [3]);
    held.complete((code: 'TEAM', memberCount: 4));
    await tester.pumpAndSettle();
    expect(repository.requested, [3]);
    expect(_card(tester).code, 'TEAM');
    await tester.drag(find.byType(HomeTeamProfile), const Offset(-330, 0));
    await tester.pumpAndSettle();
    expect(repository.requested, [3, 4, 5, 6]);
    expect(_card(tester).code, 'LAST');
  });

  testWidgets('복귀 시 이전 카드 자리를 유지하고 최신 권한이 확인된 뒤에만 공유한다', (tester) async {
    final active = ValueNotifier(false);
    final repository = _Bands();
    final share = _Share();
    await _mount(tester, repository, visible: active, share: share);
    expect(repository.lists, 0);
    active.value = true;
    await tester.pumpAndSettle();
    expect(repository.lists, 1);
    final old = _card(tester);
    final element = tester.element(find.byType(HomeTeamProfile));
    final held = Completer<BandInvite?>();
    repository.load = (_) => held.future;
    active.value = false;
    await tester.pumpAndSettle();
    active.value = true;
    await tester.pumpAndSettle();
    expect(repository.lists, 2);
    expect(tester.element(find.byType(HomeTeamProfile)), same(element));
    expect(_card(tester).onSharePressed, isNull);
    old.onSharePressed!();
    expect(share.sent, isEmpty);
    held.complete(null);
    await tester.pumpAndSettle();
    expect(find.byType(HomeTeamProfile), findsNothing);
  });

  testWidgets('팀 정보 변경·로그아웃 시 지연된 응답과 이전 초대 동작을 무효화한다', (tester) async {
    final repository = _Bands();
    final share = _Share();
    final scope = await _mount(tester, repository, share: share);
    final stale = _card(tester);
    final held = Completer<BandInvite?>();
    repository.load = (_) => held.future;
    scope.read(bandMembersRevisionProvider.notifier).bump();
    await tester.pumpAndSettle();
    expect(repository.requested, [3, 3]);
    (scope.read(sessionProvider.notifier) as _Session).change(null);
    await tester.pumpAndSettle();
    expect(find.byType(HomeTeamProfile), findsNothing);
    stale.onSharePressed!();
    expect(share.sent, isEmpty);
    held.complete((code: 'LATE', memberCount: 1));
    await tester.pumpAndSettle();
    expect(find.byType(HomeTeamProfile), findsNothing);
  });

  testWidgets('앱으로 돌아올 때 소속이 아닌 팀은 새 코드 조회가 끝나기 전부터 사라진다', (tester) async {
    final repository = _Bands();
    await _mount(tester, repository);
    final held = Completer<BandInvite?>();
    repository.ids = [4];
    repository.load = (_) => held.future;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(repository.requested, [3, 4]);
    expect(find.byType(HomeTeamProfile), findsNothing);
    held.complete((code: 'NEW1', memberCount: 4));
    await tester.pumpAndSettle();
    expect(_card(tester).code, 'NEW1');
  });

  testWidgets('같은 팀에 속한 다른 계정이라도 이전 코드와 공유를 재사용하지 않는다', (tester) async {
    final repository = _Bands();
    final share = _Share();
    final container = await _mount(tester, repository, share: share);
    final previous = _card(tester);
    final held = Completer<BandInvite?>();
    repository.load = (_) => held.future;
    (container.read(sessionProvider.notifier) as _Session).change(
      const Session(accessToken: 'next'),
    );
    container.invalidate(myBandsProvider);
    await tester.pumpAndSettle();
    expect(find.byType(HomeTeamProfile), findsNothing);
    previous.onSharePressed!();
    expect(share.sent, isEmpty);
    held.complete((code: 'NEW2', memberCount: 3));
    await tester.pumpAndSettle();
    expect(_card(tester).code, 'NEW2');
  });
}
