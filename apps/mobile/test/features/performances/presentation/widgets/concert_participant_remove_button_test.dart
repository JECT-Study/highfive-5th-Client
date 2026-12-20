import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/models/concert_participant.dart';
import 'package:highfive/features/performances/models/concert_status.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_management_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_participant_remove_button.dart';
import 'package:highfive/shared/theme/app_radius.dart';
import 'package:highfive/shared/theme/app_component_tokens.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';

void main() {
  testWidgets('popup fits compact portrait and landscape with long names', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    for (final size in [
      const Size(375, 812),
      const Size(320, 500),
      const Size(500, 320),
    ]) {
      tester.view.physicalSize = size;
      bool? result;
      await _pumpRemovalLauncher(tester, onResult: (value) => result = value);
      await tester.tap(find.byKey(const ValueKey('open-removal-popup')));
      await tester.pumpAndSettle();

      expect(find.byType(ConcertParticipantRemovePopup), findsOneWidget);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(find.byType(AppButton), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      if (size.width == 375) {
        expect(
          tester
              .getRect(
                find.byKey(
                  const ValueKey('concert-participant-remove-dialog-content'),
                ),
              )
              .width,
          ConcertParticipantRemovePopup.dialogWidth,
        );
      }
      final buttonRects = <Rect>[];
      for (final button in find.byType(AppButton).evaluate()) {
        final rect = tester.getRect(find.byWidget(button.widget));
        buttonRects.add(rect);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(size.width));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.bottom, lessThanOrEqualTo(size.height));
        expect(rect.height, AppButtonTokens.largeHeight);
      }
      expect(buttonRects.last.left - buttonRects.first.right, AppSpacing.x2);

      await tester.tap(find.byType(AppButton).first);
      await tester.pumpAndSettle();
      expect(result, isFalse);

      result = null;
      await tester.tap(find.byKey(const ValueKey('open-removal-popup')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppButton).last);
      await tester.pumpAndSettle();
      expect(result, isTrue);
    }
  });

  testWidgets('simultaneous confirm taps never pop the underlying route', (
    tester,
  ) async {
    bool? result;
    await _pumpRemovalLauncher(tester, onResult: (value) => result = value);
    await tester.tap(find.byKey(const ValueKey('open-removal-popup')));
    await tester.pumpAndSettle();

    final confirm = find.byType(AppButton).last;
    final center = tester.getCenter(confirm);
    final firstTap = await tester.startGesture(center, pointer: 1);
    final secondTap = await tester.startGesture(center, pointer: 2);
    await firstTap.up();
    await secondTap.up();
    await tester.pumpAndSettle();

    expect(result, isTrue);
    expect(find.byKey(const ValueKey('underlying-route')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'short-name popup has a visible rounded card and readable notice',
    (tester) async {
      await _pumpRemovalLauncher(
        tester,
        onResult: (_) {},
        teamName: '오프비트',
        title: '오프비트를 공연에서 뺄까요?',
      );
      await tester.tap(find.byKey(const ValueKey('open-removal-popup')));
      await tester.pumpAndSettle();

      final dialog = tester.widget<Dialog>(find.byType(Dialog));
      expect(dialog.shape, isA<RoundedRectangleBorder>());
      expect(
        (dialog.shape! as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(AppRadius.xxl),
      );

      final noticeFinder = find.byKey(
        const ValueKey('concert-participant-remove-summary'),
      );
      final cardFinder = find.byKey(
        const ValueKey('concert-participant-remove-impact-card'),
      );
      expect(noticeFinder, findsOneWidget);
      expect(cardFinder, findsOneWidget);

      final notice = tester.widget<Text>(noticeFinder);
      final noticeColor = notice.style!.color!;
      expect(
        _contrastRatio(noticeColor, dialog.backgroundColor!),
        greaterThanOrEqualTo(4.5),
      );

      final card = tester.widget<Container>(cardFinder);
      final cardDecoration = card.decoration! as BoxDecoration;
      expect(cardDecoration.borderRadius, BorderRadius.circular(AppRadius.md));
      expect(
        find.descendant(of: cardFinder, matching: find.byType(Text)),
        findsNWidgets(3),
      );
      for (final rowElement
          in find
              .descendant(of: cardFinder, matching: find.byType(Text))
              .evaluate()) {
        final row = rowElement.widget as Text;
        expect(
          _contrastRatio(row.style!.color!, cardDecoration.color!),
          greaterThanOrEqualTo(4.5),
        );
      }
      expect(tester.getRect(cardFinder).width, greaterThan(0));
      expect(tester.getRect(noticeFinder).height, greaterThan(0));
    },
  );

  testWidgets('empty participant name keeps the actual minus icon usable', (
    tester,
  ) async {
    await _pumpParticipantRemoveButton(tester, name: '');

    final buttonFinder = find.byKey(const ValueKey('concert_remove_2'));
    expect(buttonFinder, findsOneWidget);
    expect(
      tester.getSize(buttonFinder),
      Size.square(AppIconButton.extent + AppSpacing.x1),
    );
    expect(tester.widget<AppIconButton>(buttonFinder).tooltip, isNotEmpty);

    final circleFinder = find.descendant(
      of: buttonFinder,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
      ),
    );
    final barFinder = find.descendant(
      of: buttonFinder,
      matching: find.byType(ColoredBox),
    );
    expect(circleFinder, findsOneWidget);
    expect(barFinder, findsOneWidget);

    final circle = tester.widget<Container>(circleFinder);
    final bar = tester.widget<ColoredBox>(barFinder);
    expect(tester.getSize(circleFinder), Size.square(AppSpacing.x4));
    expect(
      tester.getSize(barFinder),
      const Size(AppSpacing.x2_5, AppSpacing.x0_5),
    );
    expect(
      _contrastRatio(bar.color, (circle.decoration! as BoxDecoration).color!),
      greaterThanOrEqualTo(3),
    );
  });
}

Future<void> _pumpRemovalLauncher(
  WidgetTester tester, {
  required ValueChanged<bool?> onResult,
  String? teamName,
  String? title,
}) async {
  final effectiveTeamName = teamName ?? List.filled(40, '가나다라마바사').join();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.concertDark,
      home: Scaffold(
        key: const ValueKey('underlying-route'),
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              key: const ValueKey('open-removal-popup'),
              onPressed: () async {
                onResult(
                  await showDialog<bool>(
                    context: context,
                    builder: (_) => ConcertParticipantRemovePopup(
                      title: title ?? '$effectiveTeamName 팀을 공연에서 뺄까요?',
                      teamName: effectiveTeamName,
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _pumpParticipantRemoveButton(
  WidgetTester tester, {
  required String name,
}) async {
  const concertId = 42;
  const detail = ConcertDetail(
    concertId: concertId,
    title: 'Test concert',
    genres: [],
    recruitTeamCount: 3,
    performDate: null,
    startTime: null,
    endTime: null,
    place: null,
    address: null,
    region: null,
    rentalFee: null,
    posterImageUrl: null,
    status: ConcertStatus.preparing,
    hostBandId: 1,
    myBandIds: [1],
    myPermissions: ConcertPermissions(isHostLeader: true, isTeamLeader: true),
    recruitment: null,
    version: 1,
    updatedAt: '2026-12-20T00:00:00Z',
  );
  final concertRepository = FakeConcertRepository(concerts: [detail]);
  final participant = ConcertParticipant(bandId: 2, name: name, isHost: false);
  final participantsRepository = FakeConcertParticipantsRepository(
    participants: {
      concertId: [participant],
    },
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        concertRepositoryProvider.overrideWithValue(concertRepository),
        concertParticipantsRepositoryProvider.overrideWithValue(
          participantsRepository,
        ),
        concertManagementRepositoryProvider.overrideWithValue(
          FakeConcertManagementRepository(
            concertRepository,
            participantsRepository,
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.concertDark,
        home: Scaffold(
          body: ConcertParticipantRemoveButton(
            concertId: concertId,
            participant: participant,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

double _contrastRatio(Color foreground, Color background) {
  final foregroundLuminance = foreground.computeLuminance();
  final backgroundLuminance = background.computeLuminance();
  final lighter = foregroundLuminance > backgroundLuminance
      ? foregroundLuminance
      : backgroundLuminance;
  final darker = foregroundLuminance > backgroundLuminance
      ? backgroundLuminance
      : foregroundLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}
