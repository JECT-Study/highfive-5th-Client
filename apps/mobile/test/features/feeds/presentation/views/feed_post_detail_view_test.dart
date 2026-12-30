import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/sdk/link_opener.dart';
import 'package:highfive/features/feeds/models/feed_post.dart';
import 'package:highfive/features/feeds/presentation/providers/feed_providers.dart';
import 'package:highfive/features/feeds/presentation/views/feed_post_detail_view.dart';
import 'package:highfive/features/feeds/presentation/widgets/feed_post_manage_sheet.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';

import '../../../../helpers/fake_feed_repository.dart';

class _FakeLinkOpener extends LinkOpener {
  final opened = <String>[];

  @override
  Future<bool> openWeb(String url) async {
    opened.add(url);
    return true;
  }
}

Future<List<String>> _pump(
  WidgetTester tester,
  FakeFeedRepository repository, {
  _FakeLinkOpener? opener,
}) async {
  final events = <String>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        feedRepositoryProvider.overrideWithValue(repository),
        feedConcertRepositoryProvider.overrideWithValue(
          FakeConcertRepository(),
        ),
        feedParticipantsRepositoryProvider.overrideWithValue(
          FakeConcertParticipantsRepository(),
        ),
        feedLinkOpenerProvider.overrideWithValue(opener ?? _FakeLinkOpener()),
        feedClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 3, 2)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: FeedPostDetailView(
          concertId: feedSampleConcertId,
          feedId: 2,
          onBack: () => events.add('back'),
          onEditPost: (feedId) async => events.add('edit $feedId'),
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

FakeFeedRepository _repository({bool mine = false}) => FakeFeedRepository([
  feedPostSample(
    2,
    mine: mine,
    notice: true,
    title: '리허설 순서 확정',
    body: '10.11(일) 14:00 합주실 A룸',
    reactions: 5,
    bands: const [FeedBand(bandId: 7, name: '소음공장')],
    linkUrls: const ['https://youtu.be/x'],
  ),
])..comments[2] = [feedCommentSample(1), feedCommentSample(2, mine: true)];

void main() {
  testWidgets('본문과 댓글은 같은 너비를 쓰고 키보드 위에 하단 여백을 중복 적용하지 않는다', (tester) async {
    addTearDown(tester.view.reset);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678)
      ..viewPadding = const FakeViewPadding(right: 84, bottom: 34)
      ..padding = const FakeViewPadding(right: 84, bottom: 34);
    await _pump(tester, _repository());
    final post = find.byType(ListView);
    final send = find.byKey(FeedPostDetailView.commentSubmitKey);
    final input = find.byKey(FeedPostDetailView.commentInputKey);
    expect(tester.getRect(post).right, 466 - 84);
    expect(tester.getRect(send).right, 466 - 84 - AppSpacing.x5);
    expect(tester.getRect(input).left, AppSpacing.x5);
    expect(tester.getRect(send).bottom, 678 - 34 - AppSpacing.x1_5);

    await tester.enterText(input, '댓글을 남깁니다');
    tester.view
      ..padding = const FakeViewPadding(right: 84)
      ..viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    expect(input.hitTestable(), findsOneWidget);
    expect(send.hitTestable(), findsOneWidget);
    expect(tester.getRect(send).bottom, 678 - 260 - AppSpacing.x1_5);
    expect(tester.getRect(send).right, 466 - 84 - AppSpacing.x5);
  });

  testWidgets('글·공지 태그·공감과 댓글 수·댓글을 보인다', (tester) async {
    await _pump(tester, _repository());

    expect(find.text('게시글'), findsOneWidget);
    expect(find.text('공지'), findsOneWidget);
    expect(find.text('리허설 순서 확정'), findsOneWidget);
    expect(find.text('10.11(일) 14:00 합주실 A룸'), findsOneWidget);
    expect(find.textContaining('소음공장 · '), findsOneWidget);
    expect(find.text('공감 5   댓글 2'), findsOneWidget);
    expect(find.text('댓글 2'), findsOneWidget);
    expect(find.byKey(FeedPostDetailView.commentKey(1)), findsOneWidget);
    expect(find.byKey(FeedPostDetailView.commentKey(2)), findsOneWidget);
  });

  testWidgets('댓글을 등록하면 입력칸을 비우고 맨 뒤에 보인다', (tester) async {
    final repository = _repository();
    await _pump(tester, repository);
    final submit = find.byKey(FeedPostDetailView.commentSubmitKey);
    // 비어 있으면 등록이 꺼져 있다.
    expect(tester.widget<AppButton>(submit).onPressed, isNull);

    await tester.enterText(
      find.descendant(
        of: find.byKey(FeedPostDetailView.commentInputKey),
        matching: find.byType(TextField),
      ),
      '확인했어요!',
    );
    await tester.pump();
    await _tap(tester, submit);

    expect(repository.calls, ['comment 2 확인했어요!']);
    expect(find.text('확인했어요!'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(FeedPostDetailView.commentInputKey),
              matching: find.byType(TextField),
            ),
          )
          .controller!
          .text,
      isEmpty,
    );
    expect(find.text('댓글 3'), findsOneWidget);
  });

  testWidgets('내 댓글은 삭제 시트와 확인 팝업을 거쳐 지운다', (tester) async {
    final repository = _repository();
    await _pump(tester, repository);

    await _tap(tester, find.byKey(FeedPostDetailView.commentMoreKey(2)));
    await _tap(tester, find.byKey(FeedPostManageSheet.commentDeleteKey));
    expect(find.text('댓글을 삭제할까요?'), findsOneWidget);
    expect(find.text('삭제한 댓글은 되돌릴 수 없어요.'), findsOneWidget);
    await _tap(tester, find.text('취소'));
    expect(repository.calls, isEmpty);

    await _tap(tester, find.byKey(FeedPostDetailView.commentMoreKey(2)));
    await _tap(tester, find.byKey(FeedPostManageSheet.commentDeleteKey));
    await _tap(tester, find.widgetWithText(InkWell, '삭제').last);

    expect(repository.calls, ['deleteComment 2 2']);
    expect(find.byKey(FeedPostDetailView.commentKey(2)), findsNothing);
    expect(find.text('댓글 1'), findsOneWidget);
  });

  testWidgets('남의 글·댓글 더보기는 신고(준비 중)다', (tester) async {
    final repository = _repository();
    await _pump(tester, repository);

    await _tap(tester, find.byKey(FeedPostDetailView.commentMoreKey(1)));
    expect(find.byKey(FeedPostManageSheet.commentDeleteKey), findsNothing);
    await _tap(tester, find.byKey(FeedPostManageSheet.reportKey));
    expect(find.text('신고는 준비 중이에요.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await _tap(tester, find.byKey(FeedPostDetailView.moreKey));
    expect(
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.edit)),
      findsNothing,
    );
    expect(find.byKey(FeedPostManageSheet.reportKey), findsOneWidget);
    expect(repository.calls, isEmpty);
  });

  testWidgets('내 글 더보기에서 수정을 고르면 수정 화면을 연다', (tester) async {
    final events = await _pump(tester, _repository(mine: true));

    await _tap(tester, find.byKey(FeedPostDetailView.moreKey));
    await _tap(
      tester,
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.edit)),
    );

    expect(events, ['edit 2']);
  });

  testWidgets('내 글을 지우면 확인 뒤 뒤로 간다', (tester) async {
    final repository = _repository(mine: true);
    final events = await _pump(tester, repository);

    await _tap(tester, find.byKey(FeedPostDetailView.moreKey));
    await _tap(
      tester,
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.delete)),
    );
    expect(find.text('글을 삭제할까요?'), findsOneWidget);
    await _tap(tester, find.widgetWithText(InkWell, '삭제').last);

    expect(repository.calls, ['delete 2']);
    expect(events, ['back']);
  });

  testWidgets('링크를 누르면 앱 밖에서 연다', (tester) async {
    final opener = _FakeLinkOpener();
    await _pump(tester, _repository(), opener: opener);

    await _tap(tester, find.text('https://youtu.be/x'));

    expect(opener.opened, ['https://youtu.be/x']);
  });

  testWidgets('지워진 글이면 볼 수 없는 게시물 화면을 보이고 피드로 돌아갈 수 있다', (tester) async {
    final events = await _pump(tester, FakeFeedRepository([]));
    expect(find.byKey(FeedPostDetailView.commentInputKey), findsNothing);

    await tester.tap(find.byKey(FeedPostDetailView.backToFeedKey));
    await tester.pump();

    expect(events, contains('back'));
  });
}
