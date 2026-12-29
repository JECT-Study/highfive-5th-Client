import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/entry/data/repositories/live_entry_repository.dart';
import 'package:highfive/features/entry/data/services/live_entry_service.dart';
import 'package:highfive/features/entry/presentation/widgets/live_entry_guest_details.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_tag.dart';

import '../../../../helpers/concert_http_adapter.dart';

void main() {
  testWidgets('명단의 대기·환불 필요·입금 확인 필요를 서로 다른 경고로 표시한다', (tester) async {
    final dio = Dio(BaseOptions(baseUrl: 'https://entry.test'));
    addTearDown(() => dio.close(force: true));
    dio.httpClientAdapter = ConcertHttpAdapter(
      (_) => concertResponse({
        'bookings': [
          for (final (index, reason) in [
            null,
            'REFUND_NEEDED',
            'PAYMENT_CHECK_NEEDED',
          ].indexed)
            {
              'bookingId': index + 1,
              'name': '관객',
              'phoneLast4': '0031',
              'quantity': 2,
              'status': reason == null ? 'PAYMENT_PENDING' : 'CANCELED',
              'cancelState': reason,
            },
        ],
      }),
    );
    final repo = LiveEntryRepository(LiveEntryService(dio));
    final guests = await tester.runAsync(() => repo.search(17, '관객'));
    if (guests == null) fail('명단 응답을 읽지 못했어요.');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.concertDark,
        home: Column(
          children: [
            for (final guest in guests) LiveEntryGuestBadge(guest: guest),
          ],
        ),
      ),
    );
    final tags = tester.widgetList<AppTag>(find.byType(AppTag));
    expect(tags.map((tag) => tag.label).toSet(), hasLength(3));
    for (final tag in tags) {
      expect(tag.style, AppTagStyle.outlined);
      expect(tag.foregroundColor, AppColors.concertDark.statusDestructive);
      expect(tag.borderColor, tag.foregroundColor);
    }
    expect(guests.any((guest) => guest.canEnter), isFalse);
  });
}
