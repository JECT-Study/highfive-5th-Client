import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_account_owner_providers.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_account_owner_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';

const _host = (concertId: ticketPreviewConcertId, actorId: 'demo-host');
const _captureKey = ValueKey('accountOwner_capture');

Future<void> _mount(
  WidgetTester tester,
  ProviderContainer container, {
  String actorId = 'demo-host',
}) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: RepaintBoundary(
        key: _captureKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: TicketAccountOwnerView(actorId: actorId),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 선택적으로 실제 위젯 렌더를 저장한다. 저장 위치는 저장소 밖에서 주입한다.
Future<void> _capture(
  WidgetTester tester,
  String name, {
  required String state,
  required String route,
  required String figmaNode,
  String actorId = 'demo-host',
}) async {
  final directory = Platform.environment['JECT163_EVIDENCE_DIR'];
  if (directory == null) return;
  final onlyState = Platform.environment['JECT163_CAPTURE_STATE'];
  if (onlyState != null && onlyState != state) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_captureKey),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(directory).create(recursive: true);
    await File('$directory/$name.png').writeAsBytes(data!.buffer.asUint8List());
    await File('$directory/$name.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'image': '$name.png',
        'state': state,
        'route': route,
        'routeKind': 'widget harness stack, not an application URL',
        'figmaNode': figmaNode,
        'actorId': actorId,
        'concertId': ticketPreviewConcertId,
        'fixture': 'LocalTicketAccountOwnerRepository.members',
        'harness': 'test/features/ticketing/presentation/views/ticket_account_owner_view_test.dart',
        'sourceCopy': Directory.current.absolute.path,
        'sourceRevision':
            Platform.environment['JECT163_SOURCE_REVISION'] ??
            'uncommitted local fixture',
        'width': tester.view.physicalSize.width / tester.view.devicePixelRatio,
        'height':
            tester.view.physicalSize.height / tester.view.devicePixelRatio,
        'capturedAtUtc': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    image.dispose();
  });
}

void main() {
  testWidgets('담당자 변경 카드가 왼쪽 시스템 영역 안쪽에 정렬된다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678)
      ..padding = const FakeViewPadding(left: 84, bottom: 34);
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await _mount(tester, container);
    final rect = tester.getRect(find.byType(TicketAccountOwnerEntry));
    expect(rect.left - 84, 466 - rect.right);
    expect(rect.left, greaterThan(84));
  });

  TestWidgetsFlutterBinding.ensureInitialized();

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
    testWidgets('폭 $width 에서 선택 지정 교체 해제가 실제 저장소를 갱신한다', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 844);
      addTearDown(tester.view.reset);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await _mount(tester, container);
      final repository = container.read(ticketAccountOwnerRepositoryProvider);
      final assign = find.byKey(const ValueKey('accountOwner_assign'));
      await _capture(
        tester,
        'unassigned-${width.toInt()}',
        state: 'unassigned',
        route: 'TicketAccountOwnerView',
        figmaNode: '1514:8786',
      );
      await tester.tap(find.byKey(const ValueKey('accountOwner_change')));
      await tester.pumpAndSettle();
      expect(tester.widget<AppButton>(assign).onPressed, isNull);
      await _capture(
        tester,
        'team-a-${width.toInt()}',
        state: 'team-a',
        route: 'TicketAccountOwnerView > bottom sheet',
        figmaNode: '1596:9107',
      );

      await tester.tap(
        find.byKey(const ValueKey('accountOwner_choice_demo-member-a')),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<AppButton>(assign).onPressed, isNotNull);
      await tester.tap(
        find.byKey(const ValueKey('accountOwner_team_demo-team-b')),
      );
      await tester.pumpAndSettle();
      expect(repository.read(_host).owner, isNull);
      await tester.tap(
        find.byKey(const ValueKey('accountOwner_choice_demo-member-b')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('accountOwner_team_demo-team-a')),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<AppButton>(assign).onPressed, isNull);
      await _capture(
        tester,
        'team-a-cleared-${width.toInt()}',
        state: 'team-a-after-hidden-selection-cleared',
        route: 'TicketAccountOwnerView > bottom sheet',
        figmaNode: '1596:9107',
      );
      await tester.tap(
        find.byKey(const ValueKey('accountOwner_choice_demo-member-a')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('accountOwner_team_demo-team-b')),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<AppButton>(assign).onPressed, isNotNull);
      await _capture(
        tester,
        'team-b-${width.toInt()}',
        state: 'team-b-selected-same-member',
        route: 'TicketAccountOwnerView > bottom sheet',
        figmaNode: '1596:9239',
      );
      await tester.tap(assign);
      await tester.pumpAndSettle();
      expect(repository.read(_host).owner, isNull);
      await _capture(
        tester,
        'confirmation-${width.toInt()}',
        state: 'confirmation-before-write',
        route: 'TicketAccountOwnerView > bottom sheet > dialog',
        figmaNode: '1596:9361',
      );
      await tester.tap(find.byKey(const ValueKey('accountOwner_cancel')));
      await tester.pumpAndSettle();
      expect(repository.read(_host).owner, isNull);
      await tester.tap(assign);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('accountOwner_confirm')));
      await tester.pumpAndSettle();

      expect(repository.read(_host).owner?.id, 'demo-member-a');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('accountOwner_current')))
            .data,
        repository.read(_host).owner?.label,
      );
      await _capture(
        tester,
        'assigned-${width.toInt()}',
        state: 'assigned',
        route: 'TicketAccountOwnerView',
        figmaNode: '1596:9496',
      );

      await tester.tap(find.byKey(const ValueKey('accountOwner_change')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('accountOwner_choice_demo-member-b')),
      );
      await tester.pumpAndSettle();
      await tester.tap(assign);
      await tester.pumpAndSettle();
      expect(repository.read(_host).owner?.id, 'demo-member-a');
      await tester.tap(find.byKey(const ValueKey('accountOwner_confirm')));
      await tester.pumpAndSettle();
      expect(repository.read(_host).owner?.id, 'demo-member-b');
      final replacementLabel = repository.read(_host).owner!.label;
      expect(
        (tester.widget<SnackBar>(find.byType(SnackBar)).content as Text).data,
        contains(replacementLabel),
      );
      expect(
        repository
            .resolveActor(ticketPreviewConcertId, 'demo-member-a')
            .canConfirmOnlineDeposit,
        isFalse,
      );
      await _capture(
        tester,
        'replaced-${width.toInt()}',
        state: 'replaced',
        route: 'TicketAccountOwnerView',
        figmaNode: '1596:9496',
      );

      await tester.tap(find.byKey(const ValueKey('accountOwner_change')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('accountOwner_revoke')));
      await tester.pumpAndSettle();
      expect(repository.read(_host).owner, isNull);
      expect(
        repository
            .resolveActor(ticketPreviewConcertId, 'demo-member-b')
            .canConfirmOnlineDeposit,
        isFalse,
      );
      expect(find.byKey(const ValueKey('accountOwner_revoke')), findsNothing);
      expect(
        (tester.widget<SnackBar>(find.byType(SnackBar)).content as Text).data,
        isNot(contains(replacementLabel)),
      );
      expect(tester.takeException(), isNull);
      await _capture(
        tester,
        'revoked-${width.toInt()}',
        state: 'revoked',
        route: 'TicketAccountOwnerView',
        figmaNode: '1514:8786',
      );
    });
  }

  for (final actorId in ['demo-member-a', 'demo-member-b', 'demo-guest']) {
    testWidgets('$actorId는 관리 버튼이 없고 외부인에게 참여자가 보이지 않는다', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container
          .read(ticketAccountOwnerRepositoryProvider)
          .assign(_host, 'demo-member-a');

      await _mount(tester, container, actorId: actorId);

      expect(find.byType(AppButton), findsNothing);
      expect(
        find.byKey(const ValueKey('accountOwner_choice_demo-member-a')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('accountOwner_current')),
        actorId == 'demo-guest' ? findsNothing : findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('accountOwner_denied')),
        actorId == 'demo-guest' ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
      await _capture(
        tester,
        '$actorId-390',
        state: actorId == 'demo-guest' ? 'outsider' : 'read-only',
        route: 'TicketAccountOwnerView',
        figmaNode: '1679:8614',
        actorId: actorId,
      );
    });
  }

  testWidgets('행위자 전환 후에는 주최자의 선택과 관리 버튼이 남지 않는다', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await _mount(tester, container);
    await tester.tap(find.byKey(const ValueKey('accountOwner_change')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('accountOwner_choice_demo-member-a')),
    );
    await tester.pumpAndSettle();

    await _mount(tester, container, actorId: 'demo-guest');

    expect(find.byType(AppButton), findsNothing);
    expect(find.byKey(const ValueKey('accountOwner_denied')), findsOneWidget);
    expect(
      container.read(ticketAccountOwnerRepositoryProvider).read(_host).owner,
      isNull,
    );
  });
}
