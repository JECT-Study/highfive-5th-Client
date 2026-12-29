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
  List<FeedBand> myBands = const [FeedBand(bandId: 1, name: '소음공장')],
}) async {
  final events = <Object>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        feedRepositoryProvider.overrideWithValue(repository),
        feedClockProvider.overrideWithValue(() => DateTime(2026, 12, 3, 0, 10)),
        feedWriterProvider(feedSampleConcertId).overrideWith(
          (ref) async => FeedWriter(isHostLeader: isHostLeader, bands: myBands),
        ),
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
                onOpenPost: (feedId) => events.add('open $feedId'),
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

  testWidgets('공지는 위 공지사항에 최신 2개만, 더 있으면 더보기로 목록을 연다', (tester) async {
    final events = await _pump(
      tester,
      FakeFeedRepository([
        feedPostSample(1, notice: true),
        feedPostSample(2),
        feedPostSample(3, notice: true),
        feedPostSample(4, notice: true),
      ]),
    );
    expect(find.byKey(const ValueKey('feedTab_notice_4')), findsOneWidget);
    expect(find.byKey(const ValueKey('feedTab_notice_1')), findsNothing);
    // 공지는 아래 카드에는 다시 보이지 않는다.
    expect(find.byKey(FeedTab.cardKey(4)), findsNothing);
    expect(find.byKey(FeedTab.cardKey(2)), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('feedTab_noticesMore')));
    expect(events, ['notices']);
  });

  testWidgets('공지가 2개 이하면 더보기가 없다', (tester) async {
    await _pump(tester, FakeFeedRepository([feedPostSample(1, notice: true)]));
    expect(find.byKey(const ValueKey('feedTab_notice_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('feedTab_noticesMore')), findsNothing);
  });

  testWidgets('카드와 공지를 누르면 글 상세를 연다', (tester) async {
    final events = await _pump(
      tester,
      FakeFeedRepository([
        feedPostSample(1, notice: true, mine: false),
        feedPostSample(2),
      ]),
    );
    await _tap(tester, find.byKey(const ValueKey('feedTab_notice_1')));
    await _tap(tester, find.byKey(FeedTab.cardKey(2)));
    expect(events, ['open 1', 'open 2']);
    expect(find.byType(FeedPostManageSheet), findsNothing);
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

  testWidgets('다른 사람 글의 더보기는 신고(준비 중)만 있다', (tester) async {
    final repository = FakeFeedRepository([feedPostSample(2, mine: false)]);
    await _pump(tester, repository);

    await _tap(tester, find.byTooltip('더보기'));
    expect(
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.delete)),
      findsNothing,
    );
    await _tap(tester, find.byKey(FeedPostManageSheet.reportKey));

    expect(find.text('신고는 준비 중이에요.'), findsOneWidget);
    expect(repository.calls, isEmpty);
  });

  testWidgets('대표자가 아니면 공지 줄이 없고, 수정을 고르면 수정 화면을 연다', (tester) async {
    final events = await _pump(tester, FakeFeedRepository([feedPostSample(2)]));

    await _tap(tester, find.byTooltip('더보기'));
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

    await _tap(tester, find.byTooltip('더보기'));
    await _tap(
      tester,
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.notice)),
    );

    expect(repository.calls, ['update 2']);
    expect(find.byKey(const ValueKey('feedTab_notice_2')), findsOneWidget);
    expect(find.byKey(FeedTab.cardKey(2)), findsNothing);
  });

  testWidgets('삭제는 확인을 받은 뒤에만 보낸다', (tester) async {
    final repository = FakeFeedRepository([feedPostSample(2)]);
    await _pump(tester, repository);

    await _tap(tester, find.byTooltip('더보기'));
    await _tap(
      tester,
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.delete)),
    );
    await _tap(tester, find.text('취소'));
    expect(repository.calls, isEmpty);

    await _tap(tester, find.byTooltip('더보기'));
    await _tap(
      tester,
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.delete)),
    );
    await _tap(tester, find.text('삭제'));
    expect(repository.calls, ['delete 2']);
    expect(find.byType(FeedPostCard), findsNothing);
  });

  testWidgets('제목이 없는 글은 카드에 본문만 보인다', (tester) async {
    await _pump(tester, FakeFeedRepository([feedPostSample(2, title: '')]));
    expect(find.text('제목 2'), findsNothing);
    expect(find.text('본문'), findsOneWidget);
  });

  testWidgets('정렬 고르기 없이 최신 글이 위에 온다', (tester) async {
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
    expect(find.text('최신순'), findsNothing);
  });

  testWidgets('우리 팀에서 두 팀에 속하면 두 팀 글을 함께 보인다고 안내한다', (tester) async {
    await _pump(
      tester,
      FakeFeedRepository([feedPostSample(1, visibility: FeedVisibility.team)]),
      myBands: const [
        FeedBand(bandId: 1, name: '소음공장'),
        FeedBand(bandId: 2, name: '오프비트'),
      ],
    );
    expect(find.byKey(FeedTab.teamsNoticeKey), findsNothing);

    await _tap(tester, find.byKey(FeedTab.teamChipKey));

    expect(find.byKey(FeedTab.teamsNoticeKey), findsOneWidget);
    expect(find.textContaining('소음공장, 오프비트'), findsOneWidget);
  });

  testWidgets('한 팀에만 속하면 우리 팀에서도 안내가 없다', (tester) async {
    await _pump(
      tester,
      FakeFeedRepository([feedPostSample(1, visibility: FeedVisibility.team)]),
    );

    await _tap(tester, find.byKey(FeedTab.teamChipKey));

    expect(find.byKey(FeedTab.teamsNoticeKey), findsNothing);
  });

  testWidgets('공지는 세로로 쌓이고 우리 팀에서는 공지사항 머리줄이 없다', (tester) async {
    await _pump(
      tester,
      FakeFeedRepository([
        feedPostSample(1, notice: true),
        feedPostSample(2, notice: true),
        feedPostSample(3),
      ]),
    );
    final first = find.byKey(const ValueKey('feedTab_notice_1'));
    final second = find.byKey(const ValueKey('feedTab_notice_2'));
    final firstTop = tester.getTopLeft(first);
    final secondTop = tester.getTopLeft(second);
    expect(firstTop.dx, secondTop.dx);
    expect(firstTop.dy, isNot(secondTop.dy));
    expect(find.text('공지사항'), findsOneWidget);

    await _tap(tester, find.byKey(FeedTab.teamChipKey));

    expect(find.text('공지사항'), findsNothing);
  });
}
