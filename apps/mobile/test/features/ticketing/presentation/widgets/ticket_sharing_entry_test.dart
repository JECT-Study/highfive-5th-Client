import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/ticketing/models/ticket_role.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_sharing_entry.dart';
import 'package:highfive/features/ticketing/presentation/widgets/ticket_sharing_preview.dart';
import 'package:highfive/shared/theme/app_theme.dart';

void main() {
  testWidgets('생성된 대표자 페이지에서 공유 미리보기를 열고 원래 위치로 돌아온다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: TicketSharingEntry(
            scope: (
              actorId: ticketPreviewActorId,
              concertId: ticketPreviewConcertId,
              role: TicketRole.organizer,
            ),
          ),
        ),
      ),
    );
    final entry = find.byKey(const ValueKey('ticketSharing_open'));
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(TicketSharingPreview), findsOneWidget);
    final back = find.byKey(const ValueKey('ticketSharing_return'));
    await tester.ensureVisible(back);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.byType(TicketSharingPreview), findsNothing);
    expect(entry, findsOneWidget);
  });
}
