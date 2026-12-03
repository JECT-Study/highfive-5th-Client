import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_detail.dart';
import 'package:highfive/features/recruitments/models/recruit_post_draft.dart';
import 'package:highfive/features/recruitments/models/recruit_post_editable.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/views/recruit_post_detail_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/show/recruit_post_manage_sheet.dart';

import '../helpers/recruit_post_detail_sample.dart';

const _recruitKey = ValueKey('test_recruit');
const _searchKey = ValueKey('test_search');
const _editKey = ValueKey('test_edit');

/// 공고 수정 화면 자리가 받은 경로 값.
final _edited = <Map<String, String>>[];

class _Posts implements RecruitPostRepository {
  final fetched = <int>[];

  @override
  Future<RecruitPostDetail> fetchDetail(int recruitPostId) async {
    fetched.add(recruitPostId);
    return recruitPostDetailSample(recruitPostId: recruitPostId, mine: true);
  }

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) =>
      throw UnimplementedError();

  @override
  Future<int> create(int concertId, RecruitPostDraft draft) =>
      throw UnimplementedError();

  @override
  Future<RecruitPostEditable> fetchEditable(int recruitPostId) =>
      throw UnimplementedError();

  @override
  Future<void> update(int recruitPostId, RecruitPostDraft draft) =>
      throw UnimplementedError();

  @override
  Future<void> close(int recruitPostId) => throw UnimplementedError();

  @override
  Future<void> delete(int recruitPostId) => throw UnimplementedError();
}

/// 다른 작업이 만드는 화면 자리. 경로가 맞게 열렸는지만 본다.
GoRoute _stub(String path, Key key, {List<RouteBase> routes = const []}) =>
    GoRoute(
      path: path,
      builder: (context, state) => Scaffold(key: key),
      routes: routes,
    );

Future<({GoRouter router, _Posts posts})> _pump(
  WidgetTester tester,
  String initialLocation, {
  bool usesConcertMock = false,
}) async {
  final posts = _Posts();
  _edited.clear();
  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      // 팀 모집 탭과 그 아래 검색(JECT-191)처럼 탭에 붙은 경로가 상세보다 먼저 맞는다.
      _stub(
        AppRoutes.recruit,
        _recruitKey,
        routes: [_stub('search', _searchKey)],
      ),
      GoRoute(
        path: AppRoutes.showRecruitEdit,
        builder: (context, state) {
          _edited.add(state.pathParameters);
          return const Scaffold(key: _editKey);
        },
      ),
      recruitPostDetailRoute(usesConcertMock: usesConcertMock),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [recruitPostRepositoryProvider.overrideWithValue(posts)],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return (router: router, posts: posts);
}

void main() {
  testWidgets('주소로 바로 연 공고 상세에서 뒤로 가면 팀 모집 탭이다', (tester) async {
    final (:router, :posts) = await _pump(
      tester,
      AppRoutes.recruitDetailOf('5'),
    );

    expect(find.byType(RecruitPostDetailView), findsOneWidget);
    expect(posts.fetched, [5]);

    await tester.tap(find.byKey(const ValueKey('recruitPostDetail_back')));
    await tester.pumpAndSettle();

    expect(find.byKey(_recruitKey), findsOneWidget);
  });

  testWidgets('탭 아래 경로(검색)는 상세로 잡히지 않는다', (tester) async {
    final (router: _, :posts) = await _pump(tester, '/recruit/search');

    expect(find.byKey(_searchKey), findsOneWidget);
    expect(posts.fetched, isEmpty);
  });

  testWidgets('숫자가 아닌 공고 ID는 요청 없이 없는 공고 안내를 보인다', (tester) async {
    final (router: _, :posts) = await _pump(tester, '/recruit/abc');

    expect(find.text('공고를 찾을 수 없어요. 이미 삭제된 공고일 수 있어요.'), findsOneWidget);
    expect(posts.fetched, isEmpty);
  });

  testWidgets('공고 관리 → 공고 수정은 공연의 공고 수정 화면을 push한다', (tester) async {
    await _pump(tester, AppRoutes.recruitDetailOf('5'));

    await tester.tap(find.byKey(RecruitPostDetailView.manageKey));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        RecruitPostManageSheet.choiceKey(RecruitPostManageChoice.edit),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(_editKey), findsOneWidget);
    expect(_edited.last, {'showId': '12', 'postId': '5'});
  });

  testWidgets('주소로 바로 연 공고 상세에서 시스템 뒤로가기도 팀 모집 탭으로 간다', (tester) async {
    await _pump(tester, AppRoutes.recruitDetailOf('5'));
    expect(find.byType(RecruitPostDetailView), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byKey(_recruitKey), findsOneWidget);
  });

  testWidgets('목록에서 연 공고 상세는 시스템 뒤로가기로 목록에 돌아온다', (tester) async {
    final (:router, posts: _) = await _pump(tester, AppRoutes.recruit);
    unawaited(router.push(AppRoutes.recruitDetailOf('5')));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byKey(_recruitKey), findsOneWidget);
    expect(find.byType(RecruitPostDetailView), findsNothing);
  });

  testWidgets('MOCK_CONCERT에서는 음수(목업) 공고 ID를 상세로 연다', (tester) async {
    final (router: _, :posts) = await _pump(
      tester,
      AppRoutes.recruitDetailOf('-7'),
      usesConcertMock: true,
    );

    expect(posts.fetched, [-7]);
  });

  testWidgets('목업이 아니면 음수 공고 ID는 요청 없이 없는 공고 안내를 보인다', (tester) async {
    final (router: _, :posts) = await _pump(
      tester,
      AppRoutes.recruitDetailOf('-7'),
    );

    expect(posts.fetched, isEmpty);
    expect(find.text('공고를 찾을 수 없어요. 이미 삭제된 공고일 수 있어요.'), findsOneWidget);
  });
}
