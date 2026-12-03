import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/feeds/presentation/providers/feed_providers.dart';
import 'package:highfive/features/feeds/presentation/views/feed_notice_list_view.dart';
import 'package:highfive/features/feeds/presentation/widgets/feed_post_manage_sheet.dart';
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

  testWidgets('내 공지를 누르면 관리 시트가 뜨고 삭제할 수 있다', (tester) async {
    final repository = FakeFeedRepository([feedPostSample(1, notice: true)]);
    await _pump(tester, repository);

    await tester.tap(find.byKey(const ValueKey('feedNoticeList_1')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.delete)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제하기'));
    await tester.pumpAndSettle();

    expect(repository.calls, ['delete 1']);
    expect(find.text('아직 공지가 없어요.'), findsOneWidget);
  });
}
