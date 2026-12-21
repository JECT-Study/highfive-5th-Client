import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/loading_view.dart';

import 'concert_edit_recovery_fixture.dart';

enum _History { none, bandRemoval, previousEditorDeletion, recoveredDeletion }

const _draft = '지금 편집기의 미저장 제목';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  for (final history in _History.values) {
    for (final reload in [true, false]) {
      testWidgets(
        '${history.name}: ${reload ? 'reload' : 'refresh'} uses ordinary loading and server title',
        (tester) async {
          final fixture = ConcertEditRecoveryFixture(tester);
          await fixture.mount();
          switch (history) {
            case _History.none:
              await fixture.openEditor();
            case _History.bandRemoval:
              await fixture.openEditor();
              await fixture.closeEditor();
              await fixture.failBandRemoval();
              await fixture.openEditor();
            case _History.previousEditorDeletion:
              await fixture.openEditor();
              await tester.enterText(recoveryTitle, '이전 편집기의 초안');
              await fixture.failConcertDeletion();
              await fixture.closeEditor();
              await fixture.openEditor();
            case _History.recoveredDeletion:
              await fixture.openEditor();
              await tester.enterText(recoveryTitle, '삭제 복구 대상 제목');
              fixture.holdRecovery = true;
              await fixture.failConcertDeletion();
              try {
                expect(
                  tester.widget<TextField>(recoveryTitle).enabled,
                  isFalse,
                );
                expect(
                  tester.widget<AppButton>(recoverySave).onPressed,
                  isNull,
                );
              } finally {
                await fixture.finishRead();
              }
              expect(
                tester.widget<TextField>(recoveryTitle).controller!.text,
                '삭제 복구 대상 제목',
              );
          }
          await tester.enterText(recoveryTitle, _draft);
          await tester.pump();
          expect(tester.widget<AppButton>(recoverySave).onPressed, isNotNull);
          fixture.details.pending = Completer<ConcertDetail>();
          final reads = fixture.details.reads;
          fixture.scope.invalidate(concertDetailProvider(12), asReload: reload);
          await tester.pump();
          late (bool, bool, bool) during;
          try {
            expect(fixture.details.reads, reads + 1);
            expect(
              fixture.scope.read(concertDetailProvider(12)).isLoading,
              isTrue,
            );
            during = (
              find.byType(LoadingView).evaluate().length == 1,
              recoveryTitle.evaluate().isEmpty,
              recoverySave.evaluate().isEmpty,
            );
          } finally {
            await fixture.finishRead();
          }
          // Assert both sides together: hiding the form alone must not leave a
          // previous recovery draft to reappear when ordinary loading finishes.
          expect(
            (
              during,
              tester.widget<TextField>(recoveryTitle).controller!.text,
              tester.widget<TextField>(recoveryTitle).enabled,
              tester.widget<AppButton>(recoverySave).onPressed == null,
            ),
            ((true, true, true), recoveryDetail.title, true, true),
          );
          expect(fixture.details.writes, 0);
          expect(
            fixture.wire.requests,
            hasLength(history == _History.none ? 0 : 1),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'current editor deletion failure locks and preserves its pending recovery',
    (tester) async {
      final fixture = ConcertEditRecoveryFixture(tester);
      await fixture.mount();
      await fixture.openEditor();
      await tester.enterText(recoveryTitle, _draft);
      fixture.holdRecovery = true;
      await fixture.failConcertDeletion();
      try {
        expect(
          tester.widget<TextField>(recoveryTitle).controller!.text,
          _draft,
        );
        expect(tester.widget<TextField>(recoveryTitle).enabled, isFalse);
        expect(tester.widget<AppButton>(recoverySave).onPressed, isNull);
        expect(tester.widget<TextButton>(recoveryDelete).onPressed, isNull);
        expect(find.byType(LoadingView), findsNothing);
      } finally {
        await fixture.finishRead();
      }
      expect(tester.widget<TextField>(recoveryTitle).controller!.text, _draft);
      expect(tester.widget<TextField>(recoveryTitle).enabled, isTrue);
      expect(tester.widget<AppButton>(recoverySave).onPressed, isNotNull);
      expect(fixture.details.writes, 0);
      expect(fixture.wire.requests, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );
}
