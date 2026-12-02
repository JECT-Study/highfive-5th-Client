import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_editable.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/views/recruit_post_edit_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';

class _RecordingPosts extends Fake implements RecruitPostRepository {
  final reads = <int>[];

  @override
  Future<RecruitPostEditable> fetchEditable(int recruitPostId) async {
    reads.add(recruitPostId);
    throw const RecruitPostFailure(RecruitPostFailureReason.postMissing);
  }
}

void main() {
  for (final (mockEnabled, showId, postId, expected) in [
    (true, '990100', '-7', -7),
    (true, '990100', '990101', null),
    (true, '990100', '-0x7', null),
    (true, '990100', '0', null),
    (true, '84', '990101', 990101),
    (true, '84', '-7', null),
    (false, '990100', '-7', null),
    (false, '990100', '990101', 990101),
    (false, '84', '990101', 990101),
    (false, '84', '-7', null),
    (true, 'abc', '990101', null),
    (false, 'abc', '990101', null),
  ]) {
    testWidgets('목업 설정 $mockEnabled, 공연 $showId, 공고 $postId 경로의 조회', (
      tester,
    ) async {
      final posts = _RecordingPosts();
      final router = GoRouter(
        initialLocation: AppRoutes.showRecruitEditOf(showId, postId),
        routes: [
          mockEnabled
              ? recruitPostEditRoute(usesConcertMock: true)
              : recruitPostEditRoute(),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [recruitPostRepositoryProvider.overrideWithValue(posts)],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final view = tester.widget<RecruitPostEditView>(
        find.byType(RecruitPostEditView),
      );
      expect(view.recruitPostId, expected);
      expect(posts.reads, [?expected]);
    });
  }
}
