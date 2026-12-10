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
import 'package:highfive/shared/theme/app_theme.dart';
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
