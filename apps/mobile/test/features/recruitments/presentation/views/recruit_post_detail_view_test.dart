import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_detail.dart';
import 'package:highfive/features/recruitments/models/recruit_post_draft.dart';
import 'package:highfive/features/recruitments/models/recruit_post_editable.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/views/recruit_post_detail_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_badge.dart';
import 'package:highfive/shared/widgets/show/show_recruit_progress_card.dart';
import 'package:highfive/shared/widgets/show/recruit_post_manage_sheet.dart';
import 'package:highfive/shared/widgets/show/show_team_avatar.dart';

import '../../../../helpers/recruit_post_detail_sample.dart';
import '../../../../support/capture.dart';

class _Posts implements RecruitPostRepository {
  _Posts(this.post);

  RecruitPostDetail post;
  Object? fetchError;
  Future<void> Function() write = () async {};
  final calls = <String>[];

  @override
  Future<RecruitPostDetail> fetchDetail(int recruitPostId) async {
    calls.add('fetch');
    if (fetchError case final error?) throw error;
    return post;
  }

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) {
    calls.add('favorite $favorite');
    return write();
  }

  @override
  Future<void> close(int recruitPostId) {
    calls.add('close');
    return write();
  }

  @override
  Future<void> delete(int recruitPostId) {
    calls.add('delete');
    return write();
  }

  @override
  Future<int> create(int concertId, RecruitPostDraft draft) =>
      throw UnimplementedError();

  @override
  Future<RecruitPostEditable> fetchEditable(int recruitPostId) =>
      throw UnimplementedError();

  @override
  Future<void> update(int recruitPostId, RecruitPostDraft draft) =>
      throw UnimplementedError();
}

Future<List<String>> _pump(
  WidgetTester tester,
  _Posts posts, {
  int? recruitPostId = 5,
}) async {
  usePhoneSize(tester, width: 375, height: 1400);
  await loadCaptureFonts();
  final events = <String>[];
  await tester.pumpWidget(
    capturable(
      ProviderScope(
        overrides: [
          recruitPostRepositoryProvider.overrideWithValue(posts),
          recruitPostTodayProvider.overrideWithValue(
            () => DateTime(2026, 12, 1),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: RecruitPostDetailView(
            recruitPostId: recruitPostId,
            onBack: () => events.add('back'),
            onEdit: (concertId, postId) async =>
                events.add('edit $concertId $postId'),
            onOpenBand: (bandId) => events.add('band $bandId'),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return events;
}

void main() {
  testWidgets('상세 구분선은 화면을 채우고 본문은 하단 버튼과 같은 안전 영역에 있다', (tester) async {
    await _pump(tester, _Posts(recruitPostDetailSample()));
    const padding = FakeViewPadding(right: 84, bottom: 34);
    tester.view
      ..physicalSize = const Size(466, 678)
      ..viewPadding = padding
      ..padding = padding;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    final progress = tester.getRect(find.byType(ShowRecruitProgressCard));
    final action = tester.getRect(find.byKey(RecruitPostDetailView.inquireKey));
    expect(progress.right, action.right);
    expect(action.bottom, 678 - padding.bottom);
    expect(tester.getSize(find.byType(AppSectionDivider).first).width, 466);
  });

  testWidgets('다른 팀 공고: 공연 정보·참여 밴드와 찜·문의하기를 보인다 (1958:19035)', (tester) async {
    await _pump(tester, _Posts(recruitPostDetailSample()));
    await capture(tester, 'recruit_post_detail_other');

    expect(find.text('소음공장 합동공연'), findsOneWidget);
    expect(find.text('록, 인디 | 서울 마포구'), findsOneWidget);
    expect(find.text('모집 중'), findsOneWidget);
    expect(find.text('D-30'), findsOneWidget);
    expect(find.text('내 공고'), findsNothing);
    expect(find.text('3팀 확정, 1팀 더 모집 중'), findsOneWidget);
    expect(find.text('공연 경험이 있는 팀'), findsOneWidget);
    expect(find.text('1~3년'), findsOneWidget);
    expect(find.text('2026.10.12 (월)'), findsOneWidget);
    expect(find.text('19:00 ~ 21:00'), findsOneWidget);
    expect(find.text('홍대 놀이터'), findsOneWidget);
    expect(find.text('서울 마포구 와우산로 00 지하 1층'), findsOneWidget);
    expect(find.text('600,000원 (팀당 약 150,000원)'), findsOneWidget);
    expect(find.byType(ShowTeamAvatar), findsNWidgets(2));
    expect(find.text('주최'), findsOneWidget);

    expect(find.byKey(RecruitPostDetailView.favoriteKey), findsOneWidget);
    expect(find.byKey(RecruitPostDetailView.manageKey), findsNothing);
    expect(find.text('문의하기'), findsOneWidget);
  });

  testWidgets('참여 밴드를 누르면 그 밴드의 프로필을 연다', (tester) async {
    final events = await _pump(tester, _Posts(recruitPostDetailSample()));

    await tester.tap(find.byKey(const ValueKey('recruitPostDetail_band_2')));

    expect(events, ['band 2']);
  });

  testWidgets('마감 공고: 마감 태그와 꺼진 버튼을 보인다 (1959:19283)', (tester) async {
    await _pump(
      tester,
      _Posts(recruitPostDetailSample(closed: true, favorite: true)),
    );
    await capture(tester, 'recruit_post_detail_closed');

    expect(find.text('마감'), findsOneWidget);
    expect(find.text('모집 중'), findsNothing);
    expect(find.text('D-30'), findsNothing);
    expect(find.text('3팀 확정, 모집 마감'), findsOneWidget);
    expect(find.bySemanticsLabel('찜 해제'), findsOneWidget);

    final inquire = find.byKey(RecruitPostDetailView.inquireKey);
    expect(find.text('모집 마감된 공고예요'), findsOneWidget);
    await tester.tap(inquire);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('내 공고: 내 공고 태그와 공고 관리·받은 문의 버튼을 보인다 (1957:11295)', (
    tester,
  ) async {
    await _pump(tester, _Posts(recruitPostDetailSample(mine: true)));
    await capture(tester, 'recruit_post_detail_mine');

    expect(find.text('내 공고'), findsOneWidget);
    expect(find.byKey(RecruitPostDetailView.manageKey), findsOneWidget);
    expect(find.byKey(RecruitPostDetailView.inquiriesKey), findsOneWidget);
    expect(find.byKey(RecruitPostDetailView.favoriteKey), findsNothing);
    expect(find.text('문의하기'), findsNothing);
  });

  testWidgets('찜을 누르면 바로 바뀌고 서버에 보낸다', (tester) async {
    final posts = _Posts(recruitPostDetailSample());
    await _pump(tester, posts);

    expect(find.bySemanticsLabel('찜하기'), findsOneWidget);
    await tester.tap(find.byKey(RecruitPostDetailView.favoriteKey));
    await tester.pumpAndSettle();

    expect(posts.calls, ['fetch', 'favorite true']);
    expect(find.bySemanticsLabel('찜 해제'), findsOneWidget);
  });

  testWidgets('화면 읽기 도구로도 찜을 누를 수 있고, 요청 중에는 막힌다', (tester) async {
    final semantics = tester.ensureSemantics();
    final response = Completer<void>();
    final posts = _Posts(recruitPostDetailSample())
      ..write = () => response.future;
    await _pump(tester, posts);

    final button = find.bySemanticsLabel('찜하기');
    expect(
      tester.getSemantics(button),
      isSemantics(
        label: '찜하기',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );

    // 접근성 탭: 화면 읽기 도구가 보내는 동작과 같다.
    tester.semantics.tap(find.semantics.byLabel('찜하기'));
    await tester.pump();
    expect(posts.calls, ['fetch', 'favorite true']);

    final pending = find.bySemanticsLabel('찜 해제');
    expect(
      tester.getSemantics(pending),
      isSemantics(
        label: '찜 해제',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        isSelected: true,
        hasSelectedState: true,
      ),
    );

    response.complete();
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('찜 해제')),
      isSemantics(label: '찜 해제', isEnabled: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  testWidgets('찜이 실패하면 되돌리고 안내한다', (tester) async {
    final posts = _Posts(recruitPostDetailSample())
      ..write = () async => throw Exception('연결 끊김');
    await _pump(tester, posts);

    await tester.tap(find.byKey(RecruitPostDetailView.favoriteKey));
    await tester.pumpAndSettle();

    expect(find.text('찜하지 못했어요'), findsOneWidget);
    expect(find.bySemanticsLabel('찜하기'), findsOneWidget);
  });

  testWidgets('공고 관리 → 공고 수정은 수정 화면을 열고 돌아오면 다시 읽는다', (tester) async {
    final posts = _Posts(recruitPostDetailSample(mine: true));
    final events = await _pump(tester, posts);

    await tester.tap(find.byKey(RecruitPostDetailView.manageKey));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        RecruitPostManageSheet.choiceKey(RecruitPostManageChoice.edit),
      ),
    );
    await tester.pumpAndSettle();

    expect(events, ['edit 12 5']);
    expect(posts.calls, ['fetch', 'fetch']);
  });

  testWidgets('공고 관리 → 모집 마감은 확인 후 마감하고 마감 상태로 바뀐다', (tester) async {
    final posts = _Posts(recruitPostDetailSample(mine: true));
    posts.write = () async =>
        posts.post = recruitPostDetailSample(mine: true, closed: true);
    await _pump(tester, posts);

    await tester.tap(find.byKey(RecruitPostDetailView.manageKey));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        RecruitPostManageSheet.choiceKey(RecruitPostManageChoice.close),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('마감하기'));
    await tester.pumpAndSettle();

    expect(posts.calls, ['fetch', 'close', 'fetch']);
    expect(find.text('마감'), findsOneWidget);
  });

  testWidgets('공고 관리 → 공고 삭제는 확인 후 지우고 이전 화면으로 간다', (tester) async {
    final posts = _Posts(recruitPostDetailSample(mine: true));
    final events = await _pump(tester, posts);

    await tester.tap(find.byKey(RecruitPostDetailView.manageKey));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        RecruitPostManageSheet.choiceKey(RecruitPostManageChoice.delete),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제하기'));
    await tester.pumpAndSettle();

    expect(posts.calls, ['fetch', 'delete']);
    expect(events, ['back']);
  });

  testWidgets('없는 공고면 안내하고 이전 화면으로 갈 수 있다', (tester) async {
    final posts = _Posts(recruitPostDetailSample())
      ..fetchError = const RecruitPostFailure(
        RecruitPostFailureReason.postMissing,
      );
    final events = await _pump(tester, posts);

    expect(find.text('공고를 찾을 수 없어요. 이미 삭제된 공고일 수 있어요.'), findsOneWidget);
    await tester.tap(find.text('이전 화면으로'));
    expect(events, ['back']);
  });

  testWidgets('읽지 못하면 다시 시도할 수 있다', (tester) async {
    final posts = _Posts(recruitPostDetailSample())
      ..fetchError = Exception('연결 끊김');
    await _pump(tester, posts);

    expect(find.text('공고를 불러오지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
    posts.fetchError = null;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();

    expect(find.text('소음공장 합동공연'), findsOneWidget);
  });

  testWidgets('주소의 공고 ID가 잘못되면 요청 없이 없는 공고 안내를 보인다', (tester) async {
    final posts = _Posts(recruitPostDetailSample());
    await _pump(tester, posts, recruitPostId: null);

    expect(posts.calls, isEmpty);
    expect(find.text('공고를 찾을 수 없어요. 이미 삭제된 공고일 수 있어요.'), findsOneWidget);
  });

  testWidgets('작은 화면에서도 넘치지 않는다', (tester) async {
    await _pump(tester, _Posts(recruitPostDetailSample()));
    usePhoneSize(tester, width: 320, height: 568);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
