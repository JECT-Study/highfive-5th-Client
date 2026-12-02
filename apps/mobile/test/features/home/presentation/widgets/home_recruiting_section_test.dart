import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/home/presentation/providers/home_providers.dart';
import 'package:highfive/features/home/presentation/widgets/home_recruiting_section.dart';
import 'package:highfive/features/recruitments/models/recruit_post_summary.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/home/home_show_card_small.dart';

import '../../../recruitments/fake_recruit_post_list_repository.dart';

RecruitPostSummary _post(
  int id, {
  String? performDate = '2026-12-20',
  int joined = 1,
}) => RecruitPostSummary(
  recruitPostId: id,
  title: '공연 $id',
  posterImageUrl: null,
  genres: const [],
  region: '서울 마포구',
  closed: false,
  deadline: null,
  careerLevel: null,
  joinedTeamCount: joined,
  recruitTeamCount: 3,
  favorite: false,
  performDate: performDate,
);

Future<FakeRecruitPostListRepository> _pump(
  WidgetTester tester, {
  required List<RecruitPostSummary> posts,
  VoidCallback? onSeeAll,
  void Function(int)? onOpenPost,
  bool isActive = true,
  FakeRecruitPostListRepository? repository,
}) async {
  repository ??= FakeRecruitPostListRepository(posts: posts);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        homeRecruitPostRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ListView(
            children: [
              HomeRecruitingSection(
                onSeeAll: onSeeAll ?? () {},
                onOpenPost: onOpenPost,
                isActive: isActive,
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return repository;
}

void main() {
  testWidgets('공고가 없으면 섹션을 그리지 않는다', (tester) async {
    await _pump(tester, posts: const []);

    expect(find.byKey(HomeRecruitingSection.seeAllKey), findsNothing);
    expect(find.byType(HomeShowCardSmall), findsNothing);
  });

  testWidgets('모집 중 공고를 카드로 보이고 날짜·남은 팀을 잇는다', (tester) async {
    await _pump(tester, posts: [_post(1), _post(2)]);

    expect(find.byKey(HomeRecruitingSection.cardKey(1)), findsOneWidget);
    expect(find.byKey(HomeRecruitingSection.cardKey(2)), findsOneWidget);
    final card = tester.widget<HomeShowCardSmall>(
      find.byKey(HomeRecruitingSection.cardKey(1)),
    );
    expect(card.title, '공연 1');
    expect(card.details, ['12.20(일)', '2팀 남음']);
    expect(card.priceLabel, isNull);
  });

  testWidgets('날짜를 모르거나 모집이 다 찼으면 그 글자만 뺀다', (tester) async {
    await _pump(tester, posts: [_post(1, performDate: null, joined: 3)]);

    final card = tester.widget<HomeShowCardSmall>(
      find.byKey(HomeRecruitingSection.cardKey(1)),
    );
    expect(card.details, isEmpty);
  });

  testWidgets('제목 줄은 onSeeAll, 카드는 onOpenPost(공고 ID)', (tester) async {
    var seeAll = 0;
    final opened = <int>[];
    await _pump(
      tester,
      posts: [_post(7)],
      onSeeAll: () => seeAll++,
      onOpenPost: opened.add,
    );

    await tester.tap(find.byKey(HomeRecruitingSection.seeAllKey));
    await tester.tap(find.byKey(HomeRecruitingSection.cardKey(7)));

    expect(seeAll, 1);
    expect(opened, [7]);
  });

  testWidgets('onOpenPost가 없으면 카드는 버튼이 아니다', (tester) async {
    await _pump(tester, posts: [_post(7)]);

    final card = tester.widget<HomeShowCardSmall>(
      find.byKey(HomeRecruitingSection.cardKey(7)),
    );
    expect(card.onTap, isNull);
  });

  testWidgets('앱으로 돌아오면 다시 읽는다', (tester) async {
    final repository = await _pump(tester, posts: [_post(1)]);
    expect(repository.requests, hasLength(1));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(repository.requests, hasLength(2));
    expect(repository.requests.last.filter.hideClosed, isTrue);
  });

  testWidgets('다른 화면에서 홈으로 돌아오면 다시 읽고, 계속 보이는 동안은 다시 읽지 않는다', (tester) async {
    final repository = await _pump(tester, posts: [_post(1)]);
    expect(repository.requests, hasLength(1));

    await _pump(tester, posts: [], isActive: false, repository: repository);
    await _pump(tester, posts: [], isActive: true, repository: repository);
    await tester.pump();

    expect(repository.requests, hasLength(2));

    await _pump(tester, posts: [], isActive: true, repository: repository);
    await tester.pump();

    expect(repository.requests, hasLength(2));
  });
}
