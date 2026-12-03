import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/feeds/models/feed_post.dart';
import 'package:highfive/features/feeds/models/feed_post_draft.dart';
import 'package:highfive/features/feeds/presentation/providers/feed_providers.dart';
import 'package:highfive/features/feeds/presentation/widgets/feed_post_card.dart';
import 'package:highfive/features/feeds/presentation/widgets/feed_post_manage_sheet.dart';
import 'package:highfive/features/feeds/presentation/widgets/feed_tab.dart';
import 'package:highfive/shared/theme/app_theme.dart';

import '../../../../helpers/fake_feed_repository.dart';

Future<List<Object>> _pump(
  WidgetTester tester,
  FakeFeedRepository repository, {
  bool isHostLeader = false,
}) async {
  final events = <Object>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        feedRepositoryProvider.overrideWithValue(repository),
        feedClockProvider.overrideWithValue(() => DateTime(2026, 12, 3, 0, 10)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              FeedTab(
                concertId: feedSampleConcertId,
                isHostLeader: isHostLeader,
                onEditPost: (feedId) async => events.add('edit $feedId'),
                onOpenNotices: () => events.add('notices'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return events;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('글이 없으면 빈 안내를 보인다', (tester) async {
    await _pump(tester, FakeFeedRepository([]));
    expect(find.byType(FeedPostCard), findsNothing);
    expect(find.textContaining('첫 글'), findsOneWidget);
  });

  testWidgets('공지는 위 공지사항에 모이고, 더보기를 누르면 목록을 연다', (tester) async {
    final events = await _pump(
      tester,
      FakeFeedRepository([feedPostSample(1, notice: true), feedPostSample(2)]),
    );
    expect(find.byKey(const ValueKey('feedTab_notice_1')), findsOneWidget);
    // 공지는 아래 카드에는 다시 보이지 않는다.
    expect(find.byKey(FeedTab.cardKey(1)), findsNothing);
    expect(find.byKey(FeedTab.cardKey(2)), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('feedTab_noticesMore')));
    expect(events, ['notices']);
  });

  testWidgets('우리 팀 칩은 팀 공개 글만 보인다', (tester) async {
    await _pump(
      tester,
      FakeFeedRepository([
        feedPostSample(1),
        feedPostSample(2, visibility: FeedVisibility.team),
      ]),
    );
    await _tap(tester, find.byKey(FeedTab.teamChipKey));
    expect(find.byKey(FeedTab.cardKey(1)), findsNothing);
    expect(find.byKey(FeedTab.cardKey(2)), findsOneWidget);
  });

  testWidgets('하트를 누르면 저장소에 보낸다', (tester) async {
    final repository = FakeFeedRepository([feedPostSample(2, reactions: 1)]);
    await _pump(tester, repository);

    await _tap(tester, find.byKey(FeedPostCard.reactionKey));

    expect(repository.calls, ['reaction 2 true']);
  });

  testWidgets('다른 사람 글에는 더보기가 없다', (tester) async {
    await _pump(tester, FakeFeedRepository([feedPostSample(2, mine: false)]));
    expect(find.byTooltip('글 관리'), findsNothing);
  });

  testWidgets('대표자가 아니면 공지 줄이 없고, 수정을 고르면 수정 화면을 연다', (tester) async {
    final events = await _pump(tester, FakeFeedRepository([feedPostSample(2)]));

    await _tap(tester, find.byTooltip('글 관리'));
    expect(
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.notice)),
      findsNothing,
    );
    await _tap(
      tester,
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.edit)),
    );
    expect(events, ['edit 2']);
  });

  testWidgets('대표자는 내 글을 공지로 올린다', (tester) async {
    final repository = FakeFeedRepository([feedPostSample(2)]);
    await _pump(tester, repository, isHostLeader: true);

    await _tap(tester, find.byTooltip('글 관리'));
    await _tap(
      tester,
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.notice)),
    );

    expect(repository.calls, ['update 2']);
    expect(find.byKey(const ValueKey('feedTab_notice_2')), findsOneWidget);
    expect(find.byKey(FeedTab.cardKey(2)), findsNothing);

    // 공지 줄에는 더보기가 없어, 내 공지를 누르면 관리 시트로 공지를 내린다.
    await _tap(tester, find.byKey(const ValueKey('feedTab_notice_2')));
    expect(find.text('공지 내리기'), findsOneWidget);
    await _tap(
      tester,
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.notice)),
    );
    expect(repository.calls, ['update 2', 'update 2']);
    expect(find.byKey(FeedTab.cardKey(2)), findsOneWidget);
  });

  testWidgets('남의 공지는 눌러도 관리 시트가 뜨지 않는다', (tester) async {
    await _pump(
      tester,
      FakeFeedRepository([feedPostSample(1, notice: true, mine: false)]),
      isHostLeader: true,
    );
    await tester.tap(find.byKey(const ValueKey('feedTab_notice_1')));
    await tester.pumpAndSettle();
    expect(find.byType(FeedPostManageSheet), findsNothing);
  });

  testWidgets('삭제는 확인을 받은 뒤에만 보낸다', (tester) async {
    final repository = FakeFeedRepository([feedPostSample(2)]);
    await _pump(tester, repository);

    await _tap(tester, find.byTooltip('글 관리'));
    await _tap(
      tester,
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.delete)),
    );
    await _tap(tester, find.text('취소'));
    expect(repository.calls, isEmpty);

    await _tap(tester, find.byTooltip('글 관리'));
    await _tap(
      tester,
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.delete)),
    );
    await _tap(tester, find.text('삭제하기'));
    expect(repository.calls, ['delete 2']);
    expect(find.byType(FeedPostCard), findsNothing);
  });

  testWidgets('제목이 없는 글은 카드에 본문만 보인다', (tester) async {
    await _pump(
      tester,
      FakeFeedRepository([feedPostSample(2).copyWith(title: '')]),
    );
    expect(find.text('제목 2'), findsNothing);
    expect(find.text('본문'), findsOneWidget);
  });

  testWidgets('정렬을 오래된순으로 바꾸면 카드 순서가 바뀐다', (tester) async {
    await _pump(
      tester,
      FakeFeedRepository([
        feedPostSample(1, createdAt: DateTime(2026, 12, 2)),
        feedPostSample(2, createdAt: DateTime(2026, 12, 1)),
      ]),
    );
    double top(int feedId) =>
        tester.getTopLeft(find.byKey(FeedTab.cardKey(feedId))).dy;
    expect(top(1), lessThan(top(2)));

    await _tap(tester, find.byKey(FeedTab.sortKey));
    await _tap(tester, find.byKey(FeedTab.sortOptionKey(FeedSort.oldest)));

    expect(find.text('오래된순'), findsOneWidget);
    expect(top(2), lessThan(top(1)));
  });
}
