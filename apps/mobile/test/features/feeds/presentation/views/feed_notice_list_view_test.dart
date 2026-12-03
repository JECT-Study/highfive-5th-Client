import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/feeds/presentation/providers/feed_providers.dart';
import 'package:highfive/features/feeds/presentation/views/feed_notice_list_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';

import '../../../../helpers/fake_feed_repository.dart';

Future<void> _pump(WidgetTester tester, FakeFeedRepository repository) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [feedRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: FeedNoticeListView(concertId: feedSampleConcertId, onBack: () {}),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('공지만 모아 보인다', (tester) async {
    await _pump(
      tester,
      FakeFeedRepository([
        feedPostSample(1, notice: true),
        feedPostSample(2),
        feedPostSample(3, notice: true),
      ]),
    );
    expect(find.byKey(const ValueKey('feedNoticeList_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('feedNoticeList_2')), findsNothing);
    expect(find.byKey(const ValueKey('feedNoticeList_3')), findsOneWidget);
  });

  testWidgets('공지가 없으면 빈 안내를 보인다', (tester) async {
    await _pump(tester, FakeFeedRepository([feedPostSample(2)]));
    expect(find.text('아직 공지가 없어요.'), findsOneWidget);
  });
}
