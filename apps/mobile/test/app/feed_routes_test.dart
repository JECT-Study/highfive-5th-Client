import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/feeds/models/feed_failure.dart';
import 'package:highfive/features/feeds/presentation/providers/feed_providers.dart';
import 'package:highfive/features/feeds/presentation/views/feed_notice_list_view.dart';
import 'package:highfive/features/feeds/presentation/views/feed_post_detail_view.dart';
import 'package:highfive/features/feeds/presentation/views/feed_post_write_view.dart';
import 'package:highfive/features/feeds/presentation/widgets/feed_post_card.dart';
import 'package:highfive/features/feeds/presentation/widgets/feed_post_form.dart';
import 'package:highfive/features/feeds/presentation/widgets/feed_post_manage_sheet.dart';
import 'package:highfive/features/feeds/presentation/widgets/feed_tab.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/shared/theme/app_theme.dart';

import '../helpers/fake_feed_repository.dart';

const _showId = '12';

/// 공연 페이지 자리에 피드 탭만 그린다. 글쓰기는 push로 연다.
GoRoute _showRoute() => GoRoute(
  path: AppRoutes.show,
  builder: (context, state) => Scaffold(
    body: CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: TextButton(
            key: const ValueKey('test_write'),
            onPressed: () => context.push(AppRoutes.showFeedNewOf(_showId)),
            child: const Text('글쓰기'),
          ),
        ),
        FeedTab(
          concertId: 12,
          isHostLeader: true,
          onOpenPost: (feedId) =>
              context.push(AppRoutes.showFeedPostOf(_showId, '$feedId')),
        ),
      ],
    ),
  ),
);

Future<GoRouter> _pump(
  WidgetTester tester,
  FakeFeedRepository repository, {
  required String initialLocation,
}) async {
  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      _showRoute(),
      feedPostWriteRoute(editing: false),
      feedNoticeListRoute(),
      feedPostWriteRoute(editing: true),
      feedPostDetailRoute(),
    ],
  );
  addTearDown(router.dispose);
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
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Future<void> _fillBody(WidgetTester tester) async {
  await tester.enterText(find.byKey(FeedPostForm.titleKey), '리허설');
  await tester.enterText(
    find.descendant(
      of: find.byKey(FeedPostForm.bodyKey),
      matching: find.byType(TextField),
    ),
    '토요일 3시',
  );
  await tester.pump();
}

void main() {
  testWidgets('글쓰기 주소로 바로 열어도 시스템 뒤로 가기는 공연 페이지로 간다', (tester) async {
    await _pump(
      tester,
      FakeFeedRepository([]),
      initialLocation: AppRoutes.showFeedNewOf(_showId),
    );
    expect(find.byType(FeedPostWriteView), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(FeedPostWriteView), findsNothing);
    expect(find.byType(FeedTab), findsOneWidget);
  });

  testWidgets('공지사항 주소로 바로 열어도 시스템 뒤로 가기는 공연 페이지로 간다', (tester) async {
    await _pump(
      tester,
      FakeFeedRepository([]),
      initialLocation: AppRoutes.showFeedNoticesOf(_showId),
    );
    expect(find.byType(FeedNoticeListView), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(FeedTab), findsOneWidget);
  });

  testWidgets('수정 주소의 글 ID가 숫자가 아니면 요청 없이 안내한다', (tester) async {
    final repository = FakeFeedRepository([feedPostSample(2)]);
    await _pump(
      tester,
      repository,
      initialLocation: AppRoutes.showFeedPostEditOf(_showId, 'abc'),
    );
    expect(
      tester
          .widget<FeedPostWriteView>(find.byType(FeedPostWriteView))
          .concertId,
      isNull,
    );
    expect(repository.calls, isEmpty);
  });

  testWidgets('올리기 응답 전에 글쓰기를 닫아도, 응답이 오면 피드에 글이 보인다', (tester) async {
    final repository = FakeFeedRepository([])..gate = Completer();
    await _pump(tester, repository, initialLocation: AppRoutes.showOf(_showId));
    await tester.tap(find.byKey(const ValueKey('test_write')));
    await tester.pumpAndSettle();
    await _fillBody(tester);
    await tester.tap(find.byKey(FeedPostWriteView.submitKey));
    await tester.pump();
    expect(repository.calls, ['create']);

    // 응답 전에 닫는다.
    await tester.tap(find.byKey(FeedPostWriteView.closeKey));
    await tester.pumpAndSettle();
    expect(find.byType(FeedPostWriteView), findsNothing);
    expect(find.byKey(FeedTab.cardKey(99)), findsNothing);

    repository.gate!.complete();
    await tester.pumpAndSettle();

    // 닫힌 화면은 다시 닫히지 않고(공연 페이지에 머문다), 피드는 저장소 변경을 듣고 글을 보인다.
    expect(find.byType(FeedTab), findsOneWidget);
    expect(find.byKey(FeedTab.cardKey(99)), findsOneWidget);
  });

  testWidgets('올리기 응답 전에 닫았는데 실패하면, 닫힌 화면의 안내를 띄우지 않는다', (tester) async {
    final repository = FakeFeedRepository([])
      ..gate = Completer()
      ..failure = const FeedFailure(FeedFailureReason.failed);
    await _pump(tester, repository, initialLocation: AppRoutes.showOf(_showId));
    await tester.tap(find.byKey(const ValueKey('test_write')));
    await tester.pumpAndSettle();
    await _fillBody(tester);
    await tester.tap(find.byKey(FeedPostWriteView.submitKey));
    await tester.pump();
    await tester.tap(find.byKey(FeedPostWriteView.closeKey));
    await tester.pumpAndSettle();

    repository.gate!.complete();
    await tester.pumpAndSettle();

    expect(find.text('글을 올리지 못했어요'), findsNothing);
    expect(find.byType(FeedTab), findsOneWidget);
    expect(find.byType(FeedPostCard), findsNothing);
  });

  testWidgets('글 상세 주소로 바로 열어도 시스템 뒤로 가기는 공연 페이지로 간다', (tester) async {
    await _pump(
      tester,
      FakeFeedRepository([feedPostSample(2)]),
      initialLocation: AppRoutes.showFeedPostOf(_showId, '2'),
    );
    expect(find.byType(FeedPostDetailView), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(FeedPostDetailView), findsNothing);
    expect(find.byType(FeedTab), findsOneWidget);
  });

  testWidgets('글 상세 주소의 글 ID가 숫자가 아니면 요청 없이 안내한다', (tester) async {
    final repository = FakeFeedRepository([feedPostSample(2)]);
    await _pump(
      tester,
      repository,
      initialLocation: AppRoutes.showFeedPostOf(_showId, 'abc'),
    );
    expect(find.text('글을 찾을 수 없어요.'), findsOneWidget);
    expect(repository.reads, isEmpty);
  });

  testWidgets('카드를 눌러 연 글을 상세에서 지우면 피드로 돌아오고 카드가 빠진다', (tester) async {
    final repository = FakeFeedRepository([feedPostSample(2)]);
    await _pump(tester, repository, initialLocation: AppRoutes.showOf(_showId));

    await tester.tap(find.byKey(FeedTab.cardKey(2)));
    await tester.pumpAndSettle();
    expect(find.byType(FeedPostDetailView), findsOneWidget);

    await tester.tap(find.byKey(FeedPostDetailView.moreKey));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(FeedPostManageSheet.choiceKey(FeedPostManageChoice.delete)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(InkWell, '삭제').last);
    await tester.pumpAndSettle();

    expect(repository.calls, ['delete 2']);
    expect(find.byType(FeedPostDetailView), findsNothing);
    expect(find.byKey(FeedTab.cardKey(2)), findsNothing);
  });

  testWidgets('글 상세에서 시스템 뒤로 가기를 누르면 피드로 돌아온다', (tester) async {
    await _pump(
      tester,
      FakeFeedRepository([feedPostSample(2)]),
      initialLocation: AppRoutes.showOf(_showId),
    );
    await tester.tap(find.byKey(FeedTab.cardKey(2)));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(FeedPostDetailView), findsNothing);
    expect(find.byKey(FeedTab.cardKey(2)), findsOneWidget);
  });
}
