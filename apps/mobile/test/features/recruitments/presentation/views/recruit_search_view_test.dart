import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';
import 'package:highfive/features/recruitments/models/recruit_post_summary.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/view_models/recruit_recent_searches_view_model.dart';
import 'package:highfive/features/recruitments/presentation/views/recruit_search_view.dart';
import 'package:highfive/features/recruitments/presentation/widgets/recruit_empty_state.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_tab_list.dart';
import 'package:highfive/shared/widgets/list/show_list_item.dart';

import '../../fake_recruit_post_list_repository.dart';

final _post = RecruitPostSummary(
  recruitPostId: 1,
  title: '소음공장 합동공연',
  posterImageUrl: null,
  genres: const [RecruitGenre.rock],
  region: '서울 마포구',
  closed: false,
  deadline: null,
  careerLevel: RecruitCareerLevel.any,
  joinedTeamCount: 0,
  recruitTeamCount: 2,
  favorite: false,
);

Future<({FakeRecruitPostListRepository repository, List<String> events})> _pump(
  WidgetTester tester, {
  List<RecruitPostSummary>? posts,
}) async {
  final repository = FakeRecruitPostListRepository(posts: posts ?? [_post]);
  final events = <String>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        recruitPostListRepositoryProvider.overrideWithValue(repository),
        recruitPostTodayProvider.overrideWithValue(() => DateTime(2026, 12, 1)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: RecruitSearchView(onBack: () => events.add('back')),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (repository: repository, events: events);
}

Finder get _field => find.byKey(const ValueKey('recruitSearch_field'));

void main() {
  testWidgets('검색창을 다시 눌러 키보드가 올라와도 공고와 팀 검색 및 필터에 접근한다', (tester) async {
    const size = Size(404, 568);
    const keyboard = 300.0;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size
      ..viewPadding = const FakeViewPadding(right: 84, top: 24, bottom: 34)
      ..padding = const FakeViewPadding(right: 84, top: 24)
      ..viewInsets = const FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.reset);
    final (:repository, events: _) = await _pump(tester);
    final input = find.descendant(
      of: _field,
      matching: find.byType(EditableText),
    );
    await tester.enterText(input, '소음');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(repository.requests.single.filter.keyword, '소음');
    expect(repository.bandRequests.single.filter.keyword, '소음');
    await tester.tap(input);
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(input).focusNode.hasFocus, isTrue);
    expect(tester.getBottomRight(_field).dy, lessThan(size.height - keyboard));
    final filter = find.byKey(const ValueKey('recruitFilter_all'));
    await tester.tap(filter);
    await tester.pumpAndSettle();
    final apply = find.byKey(const ValueKey('recruitFilter_apply'));
    await tester.ensureVisible(apply);
    await tester.pumpAndSettle();
    expect(
      tester.getBottomRight(apply).dy,
      lessThanOrEqualTo(size.height - keyboard),
    );
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(apply, findsNothing);
    final tabs = find.descendant(
      of: find.byType(AppTabList),
      matching: find.byType(InkWell),
    );
    await tester.tap(tabs.last);
    await tester.pumpAndSettle();
    final repeat = find.byKey(const ValueKey('recruitBands_searchAgain'));
    await tester.ensureVisible(repeat);
    await tester.pumpAndSettle();
    expect(
      tester.getBottomRight(repeat).dy,
      lessThanOrEqualTo(size.height - keyboard),
    );
    await tester.tap(repeat);
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(input).focusNode.hasFocus, isTrue);
  });

  testWidgets('검색 결과와 긴 최근 검색어의 삭제 버튼은 입력창 오른쪽을 넘지 않는다', (tester) async {
    const padding = FakeViewPadding(right: 84, bottom: 34);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678)
      ..viewPadding = padding
      ..padding = padding;
    addTearDown(tester.view.reset);
    await _pump(tester);
    final keyword = '검색어' * 30;
    await tester.enterText(
      find.descendant(of: _field, matching: find.byType(EditableText)),
      keyword,
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    final right = tester.getTopRight(_field).dx;
    expect(tester.getTopRight(find.byType(ShowListItem)).dx, right);

    await tester.tap(find.byKey(const ValueKey('recruitSearch_clear')));
    await tester.pumpAndSettle();
    final remove = find.byKey(ValueKey('recruitSearch_remove_$keyword'));
    expect(tester.getTopRight(remove).dx, lessThanOrEqualTo(right));
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(remove, findsNothing);
  });

  testWidgets('검색어를 넣기 전에는 목록을 읽지 않는다', (tester) async {
    final (:repository, events: _) = await _pump(tester);

    expect(repository.requests, isEmpty);
    expect(find.byType(ShowListItem), findsNothing);
  });

  testWidgets('검색하면 결과와 최근 검색어가 생긴다', (tester) async {
    final (:repository, events: _) = await _pump(tester);

    await tester.enterText(
      find.descendant(of: _field, matching: find.byType(EditableText)),
      ' 소음 ',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(repository.requests.single.filter.keyword, '소음');
    expect(find.byType(ShowListItem), findsOneWidget);
    expect(find.text('공고 1'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(RecruitSearchView)),
    );
    expect(container.read(recruitRecentSearchesProvider), ['소음']);
  });

  testWidgets('지우기를 누르면 최근 검색어 화면으로 돌아가고, 칩을 누르면 다시 검색한다', (tester) async {
    final (:repository, events: _) = await _pump(tester);
    final input = find.descendant(
      of: _field,
      matching: find.byType(EditableText),
    );
    await tester.enterText(input, '소음');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('recruitSearch_clear')));
    await tester.pumpAndSettle();

    expect(find.byType(ShowListItem), findsNothing);
    expect(
      find.byKey(const ValueKey('recruitSearch_recent_소음')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('recruitSearch_recent_소음')));
    await tester.pumpAndSettle();

    expect(repository.requests, hasLength(2));
    expect(find.byType(ShowListItem), findsOneWidget);
  });

  testWidgets('최근 검색어 하나 지우기·전체 삭제', (tester) async {
    await _pump(tester);
    final input = find.descendant(
      of: _field,
      matching: find.byType(EditableText),
    );
    for (final keyword in ['홍대', '소음']) {
      await tester.enterText(input, keyword);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const ValueKey('recruitSearch_clear')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('recruitSearch_remove_홍대')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recruitSearch_recent_홍대')), findsNothing);
    expect(
      find.byKey(const ValueKey('recruitSearch_recent_소음')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('recruitSearch_clearRecent')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recruitSearch_recent_소음')), findsNothing);
  });

  testWidgets('결과가 없으면 다른 키워드로 검색하기로 입력창에 돌아간다', (tester) async {
    await _pump(tester, posts: const []);
    final input = find.descendant(
      of: _field,
      matching: find.byType(EditableText),
    );
    await tester.enterText(input, '없는말');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.byType(RecruitEmptyState), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('recruitList_searchAgain')));
    await tester.pumpAndSettle();

    final editable = tester.widget<EditableText>(input);
    expect(editable.focusNode.hasFocus, isTrue);
    expect(editable.controller.selection.extentOffset, '없는말'.length);
  });

  testWidgets('뒤로 가기는 onBack', (tester) async {
    final (repository: _, :events) = await _pump(tester);

    await tester.tap(find.byKey(const ValueKey('recruitSearch_back')));

    expect(events, ['back']);
  });
}
