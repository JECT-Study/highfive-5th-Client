import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_list_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_band_summary.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_filter.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';
import 'package:highfive/features/recruitments/models/recruit_post_summary.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/views/recruitment_list_view.dart';
import 'package:highfive/features/recruitments/presentation/widgets/recruit_empty_state.dart';
import 'package:highfive/features/recruitments/presentation/widgets/recruit_post_filter_sheet.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_tab_list.dart';
import 'package:highfive/shared/widgets/app_tag.dart';
import 'package:highfive/shared/widgets/list/show_list_item.dart';

import '../../fake_recruit_post_list_repository.dart';

RecruitPostSummary _post(
  int id, {
  bool closed = false,
  bool favorite = false,
  DateTime? deadline,
}) => RecruitPostSummary(
  recruitPostId: id,
  title: '공연 $id',
  posterImageUrl: null,
  genres: const [RecruitGenre.rock, RecruitGenre.indie],
  region: '서울 마포구',
  closed: closed,
  deadline: deadline,
  careerLevel: RecruitCareerLevel.oneToThreeYears,
  joinedTeamCount: 1,
  recruitTeamCount: 3,
  favorite: favorite,
);

/// 목록을 읽지 못하는 저장소. 두 번째부터는 [then]으로 넘긴다.
class _FailingOnce extends FakeRecruitPostListRepository {
  _FailingOnce(this.then);

  final List<RecruitPostSummary> then;
  bool _failed = false;

  @override
  Future<RecruitPostPage> fetchPage(
    RecruitPostFilter filter, {
    required int page,
  }) async {
    if (!_failed) {
      _failed = true;
      throw const RecruitPostFailure(RecruitPostFailureReason.failed);
    }
    return (items: then, hasNext: false, totalCount: then.length);
  }
}

/// 조건이 있으면 빈 목록을 주는 저장소.
class _EmptyWhenFiltered extends FakeRecruitPostListRepository {
  _EmptyWhenFiltered({super.posts, super.regions});

  @override
  Future<RecruitPostPage> fetchPage(
    RecruitPostFilter filter, {
    required int page,
  }) async {
    requests.add((filter: filter, page: page));
    final empty = filter != const RecruitPostFilter();
    return (
      items: empty ? const <RecruitPostSummary>[] : posts,
      hasNext: false,
      totalCount: empty ? 0 : posts.length,
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  RecruitPostListRepository repository, {
  VoidCallback? onSearch,
  VoidCallback? onOpenFavorites,
  ValueChanged<int>? onOpenPost,
  Widget Function(int)? bandInquiryAction,
  ValueChanged<int>? onOpenBand,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        recruitPostListRepositoryProvider.overrideWithValue(repository),
        recruitPostTodayProvider.overrideWithValue(() => DateTime(2026, 12, 1)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: RecruitmentListView(
          onSearch: onSearch,
          onOpenFavorites: onOpenFavorites,
          onOpenPost: onOpenPost,
          bandInquiryAction: bandInquiryAction,
          onOpenBand: onOpenBand,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('필터와 탭, 목록은 시스템 영역이 바뀌어도 같은 너비를 쓴다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678);
    addTearDown(tester.view.reset);
    await _pump(tester, FakeRecruitPostListRepository(posts: [_post(1)]));
    for (final padding in [
      const FakeViewPadding(right: 84, bottom: 34),
      const FakeViewPadding(left: 84, bottom: 34),
    ]) {
      tester.view
        ..viewPadding = padding
        ..padding = padding;
      await tester.pumpAndSettle();
      final tabs = tester.getRect(find.byType(AppTabList));
      final card = tester.getRect(find.byType(ShowListItem));
      final filter = tester.getRect(
        find.byKey(const ValueKey('recruitFilter_all')),
      );
      expect(tabs.left, padding.left);
      expect(tabs.right, 466 - padding.right);
      expect(filter.left, card.left);
      expect(card.center.dx, tabs.center.dx);
      expect(
        tester.getBottomRight(find.byType(ListView)).dy,
        678 - padding.bottom,
      );
    }
  });

  testWidgets('공고 카드와 개수를 보인다', (tester) async {
    await _pump(
      tester,
      FakeRecruitPostListRepository(
        posts: [
          _post(1, deadline: DateTime(2026, 12, 11)),
          _post(2, closed: true, favorite: true),
        ],
      ),
    );

    expect(find.text('공고 2'), findsOneWidget);
    final cards = tester
        .widgetList<ShowListItem>(find.byType(ShowListItem))
        .toList();
    expect(cards, hasLength(2));
    expect(cards[0].statusTags, [(label: 'D-10', style: AppTagStyle.outlined)]);
    expect(cards[0].details, ['서울 마포구', '연주 1~3년']);
    expect(cards[0].summary, '2팀 더 모집');
    expect(cards[0].tags, ['록', '인디']);
    expect(cards[0].bookmarked, isFalse);
    expect(cards[1].statusTags, [(label: '마감', style: AppTagStyle.neutral)]);
    expect(cards[1].bookmarked, isTrue);
  });

  testWidgets('찜 버튼을 누르면 바로 바뀌고 서버에 보낸다', (tester) async {
    final repository = FakeRecruitPostListRepository(posts: [_post(1)]);
    await _pump(tester, repository);

    await tester.tap(find.byKey(const ValueKey('showListItem_bookmark')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<ShowListItem>(find.byType(ShowListItem)).bookmarked,
      isTrue,
    );
    expect(repository.favorites.single, (id: 1, favorite: true));
  });

  testWidgets('목록을 읽지 못하면 안내하고 다시 시도한다', (tester) async {
    await _pump(tester, _FailingOnce([_post(1)]));

    expect(find.byType(RecruitEmptyState), findsOneWidget);
    expect(find.byType(ShowListItem), findsNothing);

    await tester.tap(find.byKey(const ValueKey('recruitList_retry')));
    await tester.pumpAndSettle();

    expect(find.byType(ShowListItem), findsOneWidget);
  });

  testWidgets('올라온 공고가 없으면 버튼 없는 안내', (tester) async {
    await _pump(tester, FakeRecruitPostListRepository());

    expect(find.byType(RecruitEmptyState), findsOneWidget);
    expect(
      find.byKey(const ValueKey('recruitList_clearFilters')),
      findsNothing,
    );
  });

  testWidgets('필터 시트에서 고른 조건으로 다시 읽고, 결과가 없으면 필터 초기화', (tester) async {
    final repository = _EmptyWhenFiltered(
      posts: [_post(1)],
      regions: const [RecruitRegion(code: 'SEOUL', name: '서울')],
    );
    await _pump(tester, repository);

    await tester.tap(find.byKey(const ValueKey('recruitFilter_region')));
    await tester.pumpAndSettle();
    expect(find.byType(RecruitPostFilterSheet), findsOneWidget);

    Finder inSheet(String text) => find.descendant(
      of: find.byType(RecruitPostFilterSheet),
      matching: find.text(text),
    );
    await tester.tap(inSheet('서울'));
    await tester.tap(inSheet('록'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recruitFilter_apply')));
    await tester.pumpAndSettle();

    final applied = repository.requests.last.filter;
    expect(applied.region?.code, 'SEOUL');
    expect(applied.genres, {RecruitGenre.rock});
    expect(find.byType(RecruitEmptyState), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('recruitList_clearFilters')));
    await tester.pumpAndSettle();

    expect(repository.requests.last.filter, const RecruitPostFilter());
    expect(find.byType(ShowListItem), findsOneWidget);
  });

  testWidgets('시트를 그냥 닫으면 조건을 바꾸지 않는다', (tester) async {
    await _pump(tester, FakeRecruitPostListRepository(posts: [_post(1)]));

    await tester.tap(find.byKey(const ValueKey('recruitFilter_genre')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(RecruitPostFilterSheet),
        matching: find.text('록'),
      ),
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.byType(RecruitPostFilterSheet), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('recruitFilter_genre')),
        matching: find.text('연주 장르'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('저장 아이콘은 onOpenFavorites를 부르고, 없으면 아이콘도 없다', (tester) async {
    var opened = 0;
    await _pump(
      tester,
      FakeRecruitPostListRepository(),
      onOpenFavorites: () => opened++,
    );

    await tester.tap(find.byKey(const ValueKey('recruitList_favorites')));
    expect(opened, 1);

    await _pump(tester, FakeRecruitPostListRepository());
    expect(find.byKey(const ValueKey('recruitList_favorites')), findsNothing);
  });

  testWidgets('공고 카드를 누르면 그 공고 ID로 onOpenPost를 부른다', (tester) async {
    final opened = <int>[];
    await _pump(
      tester,
      FakeRecruitPostListRepository(posts: [_post(1), _post(2)]),
      onOpenPost: opened.add,
    );

    await tester.tap(find.byKey(const ValueKey('recruitPost_2')));

    expect(opened, [2]);
  });

  testWidgets('검색 아이콘은 onSearch를 부른다', (tester) async {
    var searched = 0;
    await _pump(
      tester,
      FakeRecruitPostListRepository(),
      onSearch: () => searched++,
    );

    await tester.tap(find.byKey(const ValueKey('recruitList_search')));

    expect(searched, 1);
  });

  testWidgets('팀 탭은 팀 정보와 문의 동작을 보이고, 팀을 누르면 밴드 프로필을 연다', (tester) async {
    int? target;
    int? opened;
    await _pump(
      tester,
      FakeRecruitPostListRepository(
        posts: [_post(1)],
        bands: const [
          RecruitBandSummary(
            bandId: 9,
            name: '소음공장',
            profileImageUrl: null,
            genres: [RecruitGenre.punk],
            careerLabel: '3년 이상',
            regionCode: 'SEOUL',
            memberCount: 4,
          ),
        ],
        regions: const [RecruitRegion(code: 'SEOUL', name: '서울')],
      ),
      bandInquiryAction: (id) => IconButton(
        key: ValueKey('inquire_$id'),
        icon: const Icon(Icons.chat),
        onPressed: () => target = id,
      ),
      onOpenBand: (id) => opened = id,
    );

    expect(find.byKey(const ValueKey('inquire_9')), findsNothing);
    expect(find.text('팀 1'), findsOneWidget);
    await tester.tap(find.text('팀 1'));
    await tester.pumpAndSettle();

    final row = tester.widget<ShowListItem>(find.byType(ShowListItem));
    expect(row.title, '소음공장');
    expect(row.details, ['서울', '연주 3년 이상', '팀원 4명']);
    expect(row.tags, ['펑크']);
    expect(row.showBookmark, isFalse);
    await tester.tap(find.byKey(const ValueKey('inquire_9')));
    expect(target, 9);
    expect(opened, isNull);
    await tester.tap(find.byType(ShowListItem));
    expect(opened, 9);
  });

  testWidgets('필터 시트 개수는 칩을 빠르게 눌러도 마지막 조건만 묻는다', (tester) async {
    final repository = FakeRecruitPostListRepository(posts: [_post(1)]);
    await _pump(tester, repository);
    await tester.tap(find.byKey(const ValueKey('recruitFilter_genre')));
    await tester.pumpAndSettle();
    final before = repository.requests.length;

    for (final genre in ['록', '인디', '메탈']) {
      await tester.tap(
        find.descendant(
          of: find.byType(RecruitPostFilterSheet),
          matching: find.text(genre),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();

    final asked = repository.requests.skip(before).toList();
    expect(asked, hasLength(1));
    expect(asked.single.filter.genres, {
      RecruitGenre.rock,
      RecruitGenre.indie,
      RecruitGenre.metal,
    });
  });
}
