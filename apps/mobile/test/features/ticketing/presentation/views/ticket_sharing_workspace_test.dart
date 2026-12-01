import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/data/repositories/ticket_page_repository.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/presentation/providers/ticket_page_providers.dart';
import 'package:highfive/features/ticketing/presentation/views/ticket_preview_workspace.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_sharing_entry.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_sharing_preview.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_notice.dart';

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

Future<void> _pumpRoot(
  WidgetTester tester,
  TicketPageRepository repository, {
  ValueListenable<TicketPageScope>? actorScope,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [ticketPageRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: TicketPreviewWorkspace(
          role: TicketRole.organizer,
          actorScope: actorScope,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('실제 root의 생성된 페이지에서 공유 진입 후 같은 페이지로 복귀한다', (tester) async {
    final repository = PreviewTicketPageRepository();
    addTearDown(repository.dispose);
    final page = await repository.create(_host);
    await _pumpRoot(tester, repository);
    final entry = find.byKey(const ValueKey('ticketSharing_open'));
    await tester.scrollUntilVisible(
      entry,
      300,
      scrollable: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    expect(find.byType(TicketSharingEntry), findsOneWidget);

    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(TicketSharingPreview), findsOneWidget);
    final back = find.byKey(const ValueKey('ticketSharing_return'));
    await tester.ensureVisible(back);
    await tester.tap(back);
    await tester.pumpAndSettle();

    expect(find.byType(TicketSharingPreview), findsNothing);
    expect(find.byType(TicketPreviewWorkspace), findsOneWidget);
    expect(find.byType(TicketSharingEntry), findsOneWidget);
    expect(entry, findsOneWidget);
    expect(await repository.find(_host), same(page));
    expect(tester.takeException(), isNull);
  });

  testWidgets('아직 생성하지 않은 root 페이지에는 공유 진입이 없다', (tester) async {
    final repository = PreviewTicketPageRepository();
    addTearDown(repository.dispose);

    await _pumpRoot(tester, repository);

    expect(find.byType(TicketSharingEntry), findsNothing);
    expect(find.byType(TicketSharingPreview), findsNothing);
    expect(await repository.find(_host), isNull);
    expect(tester.takeException(), isNull);
  });

  for (final roundTrip in [false, true]) {
    testWidgets('역할 변경 직후 이전 공유 진입은 거부된다 (왕복: $roundTrip)', (tester) async {
      final repository = PreviewTicketPageRepository();
      addTearDown(repository.dispose);
      await repository.create(_host);
      final actorScope = ValueNotifier<TicketPageScope>(_host);
      addTearDown(actorScope.dispose);
      await _pumpRoot(tester, repository, actorScope: actorScope);
      final entry = find.byKey(const ValueKey('ticketSharing_open'));
      final navigate = tester.widget<AppButton>(entry).onPressed!;
      final navigator = Navigator.of(tester.element(entry));

      actorScope.value = _member;
      if (roundTrip) actorScope.value = _host;
      navigate();

      expect(navigator.canPop(), isFalse);
      await tester.pumpAndSettle();
      expect(find.byType(TicketSharingPreview), findsNothing);
    });

    testWidgets('역할 변경 직후 이전 복사는 거부된다 (왕복: $roundTrip)', (tester) async {
      final writes = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') writes.add(call);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final repository = PreviewTicketPageRepository();
      addTearDown(repository.dispose);
      await repository.create(_host);
      final actorScope = ValueNotifier<TicketPageScope>(_host);
      addTearDown(actorScope.dispose);
      await _pumpRoot(tester, repository, actorScope: actorScope);
      await tester.tap(find.byKey(const ValueKey('ticketSharing_open')));
      await tester.pumpAndSettle();
      final copy = tester
          .widget<AppButton>(find.byKey(const ValueKey('ticketSharing_copy')))
          .onPressed!;

      actorScope.value = _member;
      if (roundTrip) actorScope.value = _host;
      copy();
      await tester.idle();

      expect(writes, isEmpty);
      await tester.pumpAndSettle();
    });
  }

  testWidgets('멤버의 생성된 root는 기존 안내를 유지하고 공유 진입은 숨긴다', (tester) async {
    final repository = PreviewTicketPageRepository();
    addTearDown(repository.dispose);
    await repository.create(_host);
    final actorScope = ValueNotifier<TicketPageScope>(_member);
    addTearDown(actorScope.dispose);

    await _pumpRoot(tester, repository, actorScope: actorScope);

    expect(find.byType(TicketSharingEntry), findsNothing);
    expect(find.byType(AppNotice), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
