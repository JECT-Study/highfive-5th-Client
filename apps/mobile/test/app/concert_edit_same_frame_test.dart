import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/show/show_confirm_popup.dart';

import 'concert_edit_recovery_fixture.dart';

void main() {
  testWidgets(
    'completed same-frame refresh invalidates an open delete confirmation and old form callbacks',
    (tester) async {
      final fixture = ConcertEditRecoveryFixture(tester);
      await fixture.mount();
      await fixture.openEditor();
      await tester.enterText(recoveryTitle, '프레임 전에 폐기할 초안');
      await tester.pump();
      final oldSave = tester.widget<AppButton>(recoverySave).onPressed!;
      final oldDelete = tester.widget<TextButton>(recoveryDelete).onPressed!;
      await tester.tap(recoveryDelete);
      await tester.pumpAndSettle();
      final popup = tester.element(find.byType(ShowConfirmPopup));
      final field = tester.element(recoveryTitle);
      var rendered = false;
      tester.binding.addPostFrameCallback((_) => rendered = true);
      final reads = fixture.details.reads;
      var observedLoading = false;
      final subscription = fixture.scope.listen(concertDetailProvider(12), (
        previous,
        next,
      ) {
        if (next.isLoading) observedLoading = true;
      });
      addTearDown(subscription.close);

      await tester.runAsync(() async {
        fixture.scope.invalidate(concertDetailProvider(12));
        await fixture.scope.read(concertDetailProvider(12).future);
      });
      expect(observedLoading, isTrue);
      expect(fixture.details.reads, reads + 1);
      expect(fixture.scope.read(concertDetailProvider(12)).isLoading, isFalse);
      expect(
        fixture.scope.read(concertDetailProvider(12)).requireValue,
        recoveryDetail,
      );
      expect(rendered, isFalse);
      expect(field.mounted, isTrue);
      expect(tester.element(recoveryTitle), same(field));
      expect(popup.mounted, isTrue);

      // Complete the real pending dialog future without rendering a new frame.
      Navigator.of(popup).pop(true);
      await tester.idle();
      expect(rendered, isFalse);
      expect(field.mounted, isTrue);
      expect(tester.takeException(), isNull);
      oldSave();
      oldDelete();
      await tester.idle();
      expect(fixture.details.writes, 0);
      expect(fixture.wire.requests, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(find.byType(ShowConfirmPopup), findsNothing);
      expect(fixture.details.writes, 0);
      expect(fixture.wire.requests, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
