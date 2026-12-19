import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_detail.dart';
import 'package:highfive/features/recruitments/models/recruit_post_draft.dart';
import 'package:highfive/features/recruitments/models/recruit_post_editable.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/views/recruit_post_create_view.dart';
import 'package:highfive/features/recruitments/presentation/widgets/recruit_deadline_sheet.dart';
import 'package:highfive/features/recruitments/presentation/widgets/recruit_post_created_sheet.dart';
import 'package:highfive/features/recruitments/presentation/widgets/recruit_post_form.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/error_view.dart';
import 'package:highfive/shared/widgets/show/calendar_day_cell.dart';

/// 주최 대표자이고 공고가 없는 공연 (공연 날짜 2026-12-20).
final _concert = FakeConcertRepository.sample.copyWith(
  recruitment: null,
  myPermissions: const ConcertPermissions(
    isHostLeader: true,
    isTeamLeader: true,
  ),
);

class _Posts implements RecruitPostRepository {
  _Posts([this.error]);

  final Object? error;
  final drafts = <RecruitPostDraft>[];

  @override
  Future<int> create(int concertId, RecruitPostDraft draft) async {
    drafts.add(draft);
    if (error case final error?) throw error;
    return 5;
  }

  @override
  Future<RecruitPostEditable> fetchEditable(int recruitPostId) =>
      throw UnimplementedError();

  @override
  Future<RecruitPostDetail> fetchDetail(int recruitPostId) =>
      throw UnimplementedError();

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) =>
      throw UnimplementedError();

  @override
  Future<void> update(int recruitPostId, RecruitPostDraft draft) =>
      throw UnimplementedError();

  @override
  Future<void> close(int recruitPostId) => throw UnimplementedError();

  @override
  Future<void> delete(int recruitPostId) => throw UnimplementedError();
}

Future<List<Object>> _pump(
  WidgetTester tester, {
  ConcertDetail? concert,
  _Posts? posts,
}) async {
  final events = <Object>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        recruitPostConcertRepositoryProvider.overrideWithValue(
          FakeConcertRepository(concerts: [concert ?? _concert]),
        ),
        recruitPostRepositoryProvider.overrideWithValue(posts ?? _Posts()),
        recruitPostTodayProvider.overrideWithValue(
          () => DateTime(2026, 11, 30),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: RecruitPostCreateView(
          concertId: 12,
          onClose: () => events.add('close'),
          onCreated: events.add,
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

Future<void> _fill(WidgetTester tester) async {
  await _tap(
    tester,
    find.byKey(RecruitPostForm.careerKey(RecruitCareerLevel.any)),
  );
  await _tap(
    tester,
    find.byKey(RecruitPostForm.teamTypeKey(RecruitTeamType.anyone)),
  );
  await _tap(tester, find.byKey(RecruitPostForm.deadlineKey));
  await tester.tap(find.byKey(RecruitDeadlineSheet.nextMonthKey));
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(RecruitDeadlineSheet.dayKey(DateTime(2026, 12, 5))),
  );
  await tester.pump();
  await tester.tap(find.byKey(RecruitDeadlineSheet.confirmKey));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(RecruitPostForm.descriptionKey));
  await tester.enterText(
    find.descendant(
      of: find.byKey(RecruitPostForm.descriptionKey),
      matching: find.byType(TextField),
    ),
    '함께해요',
  );
  await tester.pump();
}

void main() {
  testWidgets('작은 화면의 키보드 위에 공고 소개의 커서와 올리기·완료 버튼을 표시한다', (tester) async {
    const safe = FakeViewPadding(right: 84, bottom: 34, top: 24);
    const size = Size(404, 568);
    const keyboard = 300.0;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size
      ..viewPadding = safe
      ..padding = safe;
    addTearDown(tester.view.reset);
    final posts = _Posts();
    final events = await _pump(tester, posts: posts);
    await _fill(tester);
    final input = find.descendant(
      of: find.byKey(RecruitPostForm.descriptionKey),
      matching: find.byType(EditableText),
    );
    final editable = tester.state<EditableTextState>(input);
    expect(editable.widget.focusNode.hasFocus, isTrue);
    tester.view
      ..viewInsets = const FakeViewPadding(bottom: keyboard)
      ..padding = const FakeViewPadding(right: 84, top: 24);
    await tester.pumpAndSettle();
    final description = List.filled(8, '합동공연 소개').join('\n');
    await tester.enterText(input, description);
    await tester.pumpAndSettle();
    final render = editable.renderEditable;
    final caret = render.getLocalRectForCaret(
      editable.widget.controller.selection.extent,
    );
    final submit = find.byKey(RecruitPostForm.submitKey);
    expect(
      render.localToGlobal(caret.bottomRight).dy,
      lessThan(tester.getTopLeft(submit).dy),
    );
    expect(
      render.localToGlobal(caret.topLeft).dy,
      greaterThan(tester.getBottomLeft(find.byType(AppTopBar)).dy),
    );
    expect(
      tester.getBottomRight(submit).dy,
      lessThanOrEqualTo(size.height - keyboard),
    );
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(posts.drafts.single.description, description);
    final done = find.byKey(RecruitPostCreatedSheet.backKey);
    await tester.ensureVisible(done);
    await tester.pumpAndSettle();
    expect(
      tester.getBottomRight(done).dy,
      lessThanOrEqualTo(size.height - keyboard),
    );
    await tester.tap(done);
    await tester.pumpAndSettle();
    expect(events, [RecruitPostCreatedAction.backToConcert]);
  });

  testWidgets('작성 입력란과 제출 버튼이 좌우 안전 영역에 맞고 하단을 한 번만 피한다', (tester) async {
    const padding = FakeViewPadding(right: 84, bottom: 34);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678)
      ..viewPadding = padding
      ..padding = padding;
    addTearDown(tester.view.reset);
    await _pump(tester);
    final field = tester.getRect(find.byKey(RecruitPostForm.descriptionKey));
    final submit = tester.getRect(find.byKey(RecruitPostForm.submitKey));
    expect(field.right, submit.right);
    expect(field.left, submit.left);
    expect(submit.center.dx, (466 - padding.right) / 2);
    expect(submit.bottom, 678 - padding.bottom - AppSpacing.x5);
  });

  testWidgets('서버의 팀 유형 6개를 모두 칩으로 보인다', (tester) async {
    await _pump(tester);

    for (final type in RecruitTeamType.values) {
      expect(find.byKey(RecruitPostForm.teamTypeKey(type)), findsOneWidget);
    }
  });

  testWidgets('빈 폼으로 올리면 보내지 않고 칸마다 안내한다', (tester) async {
    final posts = _Posts();
    await _pump(tester, posts: posts);

    await _tap(tester, find.byKey(RecruitPostForm.submitKey));

    expect(posts.drafts, isEmpty);
    for (final field in RecruitPostField.values) {
      expect(find.byKey(RecruitPostForm.errorKey(field)), findsOneWidget);
    }
  });

  testWidgets('마감일 달력은 오늘 이전과 공연 날짜 이후를 막는다', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byKey(RecruitPostForm.deadlineKey));

    bool enabled(DateTime date) =>
        tester
            .widget<CalendarDayCell>(
              find.byKey(RecruitDeadlineSheet.dayKey(date)),
            )
            .onTap !=
        null;

    expect(enabled(DateTime(2026, 11, 29)), isFalse);
    expect(enabled(DateTime(2026, 11, 30)), isTrue);
    await tester.tap(find.byKey(RecruitDeadlineSheet.nextMonthKey));
    await tester.pumpAndSettle();
    expect(enabled(DateTime(2026, 12, 20)), isTrue);
    expect(enabled(DateTime(2026, 12, 21)), isFalse);
    expect(
      tester
          .widget<IconButton>(find.byKey(RecruitDeadlineSheet.nextMonthKey))
          .onPressed,
      isNull,
    );
  });

  testWidgets('올리면 완료 시트를 띄우고 고른 행동을 넘긴다', (tester) async {
    final posts = _Posts();
    final events = await _pump(tester, posts: posts);
    await _fill(tester);

    await _tap(tester, find.byKey(RecruitPostForm.submitKey));

    expect(posts.drafts.single.deadline, DateTime(2026, 12, 5));
    expect(find.byType(RecruitPostCreatedSheet), findsOneWidget);
    await tester.tap(find.byKey(RecruitPostCreatedSheet.viewRecruitmentsKey));
    await tester.pumpAndSettle();
    expect(events, [RecruitPostCreatedAction.viewRecruitments]);
  });

  testWidgets('실패하면 입력값을 그대로 두고 다시 올릴 수 있다', (tester) async {
    final posts = _Posts(
      const RecruitPostFailure(RecruitPostFailureReason.failed),
    );
    await _pump(tester, posts: posts);
    await _fill(tester);

    await _tap(tester, find.byKey(RecruitPostForm.submitKey));
    expect(find.byType(Dialog), findsOneWidget);
    await tester.tap(
      find
          .descendant(of: find.byType(Dialog), matching: find.byType(InkWell))
          .last,
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(RecruitPostForm.submitKey));

    expect(posts.drafts, hasLength(2));
    expect(posts.drafts.last.description, '함께해요');
  });

  testWidgets('이미 공고가 있는 공연은 폼 대신 안내를 보인다', (tester) async {
    final events = await _pump(tester, concert: FakeConcertRepository.sample);

    expect(find.byKey(RecruitPostCreateView.formKey), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(ErrorView),
        matching: find.byType(InkWell),
      ),
    );
    await tester.pumpAndSettle();
    expect(events, contains('close'));
  });

  testWidgets('주최 대표자가 아니면 폼을 보이지 않는다', (tester) async {
    await _pump(
      tester,
      concert: FakeConcertRepository.sample.copyWith(recruitment: null),
    );

    expect(find.byKey(RecruitPostCreateView.formKey), findsNothing);
    expect(find.byType(ErrorView), findsOneWidget);
  });
}
