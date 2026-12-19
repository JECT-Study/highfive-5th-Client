import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/feeds/presentation/providers/feed_providers.dart';
import 'package:highfive/features/feeds/presentation/views/feed_notice_list_view.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';

import '../../../../helpers/fake_feed_repository.dart';

Future<List<int>> _pump(
  WidgetTester tester,
  FakeFeedRepository repository,
) async {
  final opened = <int>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [feedRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: FeedNoticeListView(
          concertId: feedSampleConcertId,
          onBack: () {},
          onOpenPost: opened.add,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return opened;
}

void main() {
  testWidgets('공지 목록은 오른쪽 시스템 영역과 하단 홈 표시줄을 피한다', (tester) async {
    addTearDown(tester.view.reset);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678)
      ..viewPadding = const FakeViewPadding(right: 84, bottom: 34)
      ..padding = const FakeViewPadding(right: 84, bottom: 34);
    await _pump(tester, FakeFeedRepository([feedPostSample(1, notice: true)]));
    final card = tester.getRect(find.byKey(const ValueKey('feedNoticeList_1')));
    expect(card.left, AppSpacing.x5);
    expect(card.right, 466 - 84 - AppSpacing.x5);
    expect(tester.getBottomRight(find.byType(ListView)).dy, 678 - 34);
  });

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

  testWidgets('공지를 누르면 글 상세를 연다', (tester) async {
    final opened = await _pump(
      tester,
      FakeFeedRepository([feedPostSample(1, notice: true)]),
    );
    await tester.tap(find.byKey(const ValueKey('feedNoticeList_1')));
    await tester.pumpAndSettle();
    expect(opened, [1]);
  });
}
