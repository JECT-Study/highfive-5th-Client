import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_favorite_repository.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_list_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_summary.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/widgets/recruit_favorite_list_body.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_tag.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/list/show_list_item.dart';

import '../../../../support/capture.dart';
import '../../fake_recruit_favorite_repository.dart';

final _today = DateTime(2026, 12, 1);

class _Favorites implements RecruitFavoriteRepository {
  _Favorites([List<RecruitPostSummary>? posts])
    : posts = posts ?? FakeRecruitFavoriteRepository.samples(today: _today);

  final List<RecruitPostSummary> posts;
  Object? fetchError;
  final calls = <String>[];

  @override
  Future<RecruitPostPage> fetchFavorites({required int page}) async {
    calls.add('fetch');
    if (fetchError case final error?) throw error;
    return (items: posts, hasNext: false, totalCount: posts.length);
  }

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) async =>
      calls.add('favorite $recruitPostId $favorite');
}

Future<List<String>> _pump(WidgetTester tester, _Favorites favorites) async {
  usePhoneSize(tester, width: 375, height: 812);
  await loadCaptureFonts();
  final events = <String>[];
  await tester.pumpWidget(
    capturable(
      ProviderScope(
        overrides: [
          recruitFavoriteRepositoryProvider.overrideWithValue(favorites),
          recruitPostTodayProvider.overrideWithValue(() => _today),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: Scaffold(
            body: RecruitFavoriteListBody(
              onOpenPost: (id) => events.add('open $id'),
              onBrowse: () => events.add('browse'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return events;
}

Finder _card(int id) => find.byKey(ValueKey('recruitFavorite_$id'));

Finder _bookmarkOf(int id) => find.descendant(
  of: _card(id),
  matching: find.byKey(const ValueKey('showListItem_bookmark')),
);

ShowListItem _item(WidgetTester tester, int id) => tester.widget<ShowListItem>(
  find.descendant(of: _card(id), matching: find.byType(ShowListItem)),
);

bool _bookmarked(WidgetTester tester, int id) => _item(tester, id).bookmarked;

void main() {
  testWidgets('저장한 공고 카드와 아래 안내를 보인다 (1439:10778)', (tester) async {
    await _pump(tester, _Favorites());
    await capture(tester, 'recruit_favorites_list');

    expect(find.byType(ShowListItem), findsNWidgets(3));
    expect(find.text('오합지졸2'), findsOneWidget);
    expect(_item(tester, -990201).statusTags, [
      (label: '마감', style: AppTagStyle.neutral),
    ]);
    expect(_item(tester, -990202).statusTags, [
      (label: 'D-10', style: AppTagStyle.outlined),
    ]);
    expect(find.text('마감된 공고도 목록에 남아요.'), findsOneWidget);
  });

  testWidgets('카드를 누르면 그 공고 ID로 onOpenPost를 부른다', (tester) async {
    final events = await _pump(tester, _Favorites());

    await tester.tap(find.text('Band 104'));

    expect(events, ['open -990202']);
  });

  testWidgets('찜을 풀면 선 아이콘으로 남고 되돌리기 안내가 뜬다 (1439:10922)', (tester) async {
    final favorites = _Favorites();
    await _pump(tester, favorites);

    await tester.tap(_bookmarkOf(-990201));
    await tester.pumpAndSettle();
    await capture(tester, 'recruit_favorites_released');

    expect(_bookmarked(tester, -990201), isFalse);
    expect(find.text('저장을 해제했어요.'), findsOneWidget);
    expect(find.byType(AppNotice), findsOneWidget);
    expect(favorites.calls.last, 'favorite -990201 false');
  });

  testWidgets('되돌리기를 누르면 다시 찜하고 목록에 남는다', (tester) async {
    final favorites = _Favorites();
    await _pump(tester, favorites);

    await tester.tap(_bookmarkOf(-990201));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(RecruitFavoriteListBody.undoKey));
    await tester.pumpAndSettle();

    expect(favorites.calls.last, 'favorite -990201 true');
    expect(_bookmarked(tester, -990201), isTrue);
    expect(find.text('저장을 해제했어요.'), findsNothing);
  });

  testWidgets('되돌리지 않고 안내가 닫히면 목록에서 빠진다', (tester) async {
    await _pump(tester, _Favorites());

    await tester.tap(_bookmarkOf(-990202));
    await tester.pumpAndSettle();
    // 안내가 저절로 닫힐 때까지 테스트 시계를 넘긴다.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(_card(-990202), findsNothing);
    expect(find.byType(ShowListItem), findsNWidgets(2));
  });

  testWidgets('찜한 공고가 없으면 안내와 공고 둘러보기를 보인다 (1436:8523)', (tester) async {
    final events = await _pump(tester, _Favorites(const []));
    await capture(tester, 'recruit_favorites_empty');

    expect(find.text('아직 저장한 공고가 없어요'), findsOneWidget);
    await tester.tap(find.byKey(RecruitFavoriteListBody.browseKey));
    expect(events, ['browse']);
  });

  testWidgets('읽지 못하면 안내하고 다시 시도한다', (tester) async {
    final favorites = _Favorites()
      ..fetchError = const RecruitPostFailure(RecruitPostFailureReason.failed);
    await _pump(tester, favorites);

    expect(find.text('공고를 불러오지 못했어요'), findsOneWidget);
    favorites.fetchError = null;
    await tester.tap(find.byKey(RecruitFavoriteListBody.retryKey));
    await tester.pumpAndSettle();

    expect(find.byType(ShowListItem), findsNWidgets(3));
  });

  testWidgets('작은 화면에서도 넘치지 않는다', (tester) async {
    await _pump(tester, _Favorites());
    usePhoneSize(tester, width: 320, height: 568);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
