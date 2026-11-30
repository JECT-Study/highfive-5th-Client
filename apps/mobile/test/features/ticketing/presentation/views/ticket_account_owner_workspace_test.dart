import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_settings_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/models/ticket_settings.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_account_owner_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_page_providers.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_settings_providers.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_account_owner_view.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_preview_workspace.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';

import '../../settings_fixture.dart';

const _host = (
  concertId: ticketPreviewConcertId,
  actorId: ticketPreviewActorId,
  role: TicketRole.organizer,
);
const _member = (
  concertId: ticketPreviewConcertId,
  actorId: 'demo-member-a',
  role: TicketRole.member,
);
const _ownerScope = (
  concertId: ticketPreviewConcertId,
  actorId: ticketPreviewActorId,
);
const _captureKey = ValueKey('accountOwnerWorkspace_capture');

Future<void> _prepare(ProviderContainer container) async {
  final settings = TicketSettingsRepository(
    role: _host.role,
    concert: TicketSettingsConcert.demo,
    actorId: _host.actorId,
    now: () => settingsNow,
    store: container.read(ticketSettingsStoreProvider(_host)),
  );
  settings.save(validTicketSettings());
  settings.close();
  await container.read(ticketPageRepositoryProvider).create(_host);
}

Future<ProviderContainer> _mount(
  WidgetTester tester, {
  ValueListenable<TicketPageScope>? actorScope,
  TicketPageScope scope = _host,
  bool created = true,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      child: RepaintBoundary(
        key: _captureKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: TicketPreviewWorkspace(
            concertId: scope.concertId,
            actorId: scope.actorId,
            role: scope.role,
            actorScope: actorScope,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final container = ProviderScope.containerOf(
    tester.element(find.byType(TicketPreviewWorkspace)),
    listen: false,
  );
  if (created) {
    await _prepare(container);
    await tester.pumpAndSettle();
  }
  return container;
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, String state) async {
  final directory = Platform.environment['JECT163_WORKSPACE_EVIDENCE_DIR'];
  if (directory == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_captureKey),
  );
  final width = tester.view.physicalSize.width.toInt();
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(directory).create(recursive: true);
    await File('$directory/workspace-$state-$width.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Pretendard');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      loader.addFont(
        rootBundle.load('assets/fonts/pretendard/Pretendard-$weight.otf'),
      );
    }
    await loader.load();
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('실제 workspace 폭 $width 에서 담당자를 확인 후 지정한다', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 844);
      addTearDown(tester.view.reset);
      final container = await _mount(tester);
      final owners = container.read(ticketAccountOwnerRepositoryProvider);

      expect(find.byType(TicketAccountOwnerEntry), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('accountOwner_change')),
      );
      await tester.pumpAndSettle();
      await _capture(tester, 'unassigned');
      await _tap(tester, 'accountOwner_change');
      await _tap(tester, 'accountOwner_team_demo-team-b');
      await _tap(tester, 'accountOwner_choice_demo-member-b');
      await _capture(tester, 'team-b');
      await _tap(tester, 'accountOwner_assign');
      expect(owners.read(_ownerScope).owner, isNull);
      await _capture(tester, 'confirmation');
      await _tap(tester, 'accountOwner_confirm');

      expect(owners.read(_ownerScope).owner?.id, 'demo-member-b');
      expect(
        owners
            .resolveActor(ticketPreviewConcertId, 'demo-member-b')
            .canConfirmOnlineDeposit,
        isTrue,
      );
      await _capture(tester, 'assigned');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('생성 전 workspace에는 담당자 관리 진입이 없다', (tester) async {
    await _mount(tester, created: false);
    expect(find.byType(TicketAccountOwnerEntry), findsNothing);
  });

  for (final scope in [
    _member,
    (
      concertId: ticketPreviewConcertId,
      actorId: 'demo-guest',
      role: TicketRole.outsider,
    ),
  ]) {
    testWidgets('${scope.role.name} workspace는 관리 진입을 표시하지 않는다', (
      tester,
    ) async {
      await _mount(tester, scope: scope);
      expect(find.byType(TicketAccountOwnerEntry), findsNothing);
      expect(find.byKey(const ValueKey('accountOwner_change')), findsNothing);
    });
  }

  for (final roundTrip in [false, true]) {
    testWidgets('실제 workspace의 이전 지정 확인은 전환 후 거부된다 (왕복: $roundTrip)', (
      tester,
    ) async {
      final actor = ValueNotifier<TicketPageScope>(_host);
      addTearDown(actor.dispose);
      final container = await _mount(tester, actorScope: actor);
      await _tap(tester, 'accountOwner_change');
      await _tap(tester, 'accountOwner_choice_demo-member-a');
      await _tap(tester, 'accountOwner_assign');
      final confirm = tester
          .widget<AppButton>(find.byKey(const ValueKey('accountOwner_confirm')))
          .onPressed!;

      actor.value = _member;
      if (roundTrip) actor.value = _host;
      confirm();
      await tester.idle();
      final ownerBeforePaint = container
          .read(ticketAccountOwnerRepositoryProvider)
          .read(_ownerScope)
          .owner;
      await tester.pumpAndSettle();
      expect(ownerBeforePaint, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('실제 workspace의 이전 해제는 전환 후 거부된다 (왕복: $roundTrip)', (
      tester,
    ) async {
      final actor = ValueNotifier<TicketPageScope>(_host);
      addTearDown(actor.dispose);
      final container = await _mount(tester, actorScope: actor);
      final owners = container.read(ticketAccountOwnerRepositoryProvider);
      owners.assign(_ownerScope, 'demo-member-a');
      await _tap(tester, 'accountOwner_change');
      final revoke = tester
          .widget<AppButton>(find.byKey(const ValueKey('accountOwner_revoke')))
          .onPressed!;

      actor.value = _member;
      if (roundTrip) actor.value = _host;
      revoke();
      await tester.idle();
      final ownerBeforePaint = owners.read(_ownerScope).owner?.id;
      await tester.pumpAndSettle();
      expect(ownerBeforePaint, 'demo-member-a');
      expect(tester.takeException(), isNull);
    });
  }
}
