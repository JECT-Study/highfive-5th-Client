import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_detail.dart';
import 'package:highfive/features/recruitments/models/recruit_post_draft.dart';
import 'package:highfive/features/recruitments/models/recruit_post_editable.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/views/recruit_post_edit_view.dart';
import 'package:highfive/features/recruitments/presentation/views/recruit_post_create_view.dart';
import 'package:highfive/features/recruitments/presentation/widgets/recruit_post_form.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_chip.dart';
import 'package:highfive/shared/widgets/error_view.dart';

RecruitPostEditable _post({bool closed = false}) => RecruitPostEditable(
  recruitPostId: 5,
  closed: closed,
  draft: RecruitPostDraft(
    careerLevel: RecruitCareerLevel.over3Years,
    teamTypes: const {RecruitTeamType.active},
    deadline: DateTime(2026, 12, 5),
    description: '처음 소개',
  ),
  performDate: DateTime(2026, 12, 20),
);

class _Posts implements RecruitPostRepository {
  _Posts(this.post, {this.fetchError});

  final RecruitPostEditable post;
  final Object? fetchError;
  final updates = <RecruitPostDraft>[];

  @override
  Future<RecruitPostEditable> fetchEditable(int recruitPostId) async {
    if (fetchError case final error?) throw error;
    return post;
  }

  @override
  Future<RecruitPostDetail> fetchDetail(int recruitPostId) =>
      throw UnimplementedError();

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) =>
      throw UnimplementedError();

  @override
  Future<void> update(int recruitPostId, RecruitPostDraft draft) async =>
      updates.add(draft);

  @override
  Future<int> create(int concertId, RecruitPostDraft draft) =>
      throw UnimplementedError();

  @override
  Future<void> close(int recruitPostId) => throw UnimplementedError();

  @override
  Future<void> delete(int recruitPostId) => throw UnimplementedError();
}

Future<List<String>> _pump(WidgetTester tester, _Posts posts) async {
  final events = <String>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        recruitPostRepositoryProvider.overrideWithValue(posts),
        recruitPostTodayProvider.overrideWithValue(
          () => DateTime(2026, 11, 30),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: RecruitPostEditView(
          recruitPostId: 5,
          onClose: () => events.add('close'),
          onSaved: () => events.add('saved'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return events;
}

bool _selected(WidgetTester tester, Key key) =>
    tester.widget<AppChip>(find.byKey(key)).selected;

void main() {
  testWidgets('수정 중 키보드가 올라오면 왼쪽 시스템 영역과 키보드만 피한다', (tester) async {
    const insets = FakeViewPadding(left: 84, bottom: 34);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678)
      ..viewPadding = insets
      ..padding = insets;
    addTearDown(tester.view.reset);
    await _pump(tester, _Posts(_post()));

    final input = find.descendant(
      of: find.byKey(RecruitPostForm.descriptionKey),
      matching: find.byType(EditableText),
    );
    await tester.ensureVisible(input);
    await tester.showKeyboard(input);
    const keyboard = 280.0;
    tester.view
      ..viewInsets = const FakeViewPadding(bottom: keyboard)
      ..padding = const FakeViewPadding(left: 84);
    await tester.pumpAndSettle();
    await tester.enterText(input, '함께할 팀을 모집합니다.');
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(input).focusNode.hasFocus, isTrue);
    final field = tester.getRect(find.byKey(RecruitPostForm.descriptionKey));
    final submit = tester.getRect(find.byKey(RecruitPostForm.submitKey));
    expect(field.left, insets.left + AppSpacing.x5);
    expect(field.left, submit.left);
    expect(tester.getBottomRight(input).dy, lessThanOrEqualTo(submit.top));
    expect(submit.bottom, 678 - keyboard - AppSpacing.x5);
  });

  testWidgets('읽은 공고 값으로 폼을 채운다', (tester) async {
    await _pump(tester, _Posts(_post()));

    expect(
      _selected(
        tester,
        RecruitPostForm.careerKey(RecruitCareerLevel.over3Years),
      ),
      isTrue,
    );
    expect(
      _selected(tester, RecruitPostForm.teamTypeKey(RecruitTeamType.active)),
      isTrue,
    );
    expect(find.text('처음 소개'), findsOneWidget);
  });

  testWidgets('고친 값을 보내고 저장을 알린다', (tester) async {
    final posts = _Posts(_post());
    final events = await _pump(tester, posts);

    await tester.tap(
      find.byKey(RecruitPostForm.teamTypeKey(RecruitTeamType.hobby)),
    );
    await tester.pump();
    await tester.ensureVisible(find.byKey(RecruitPostForm.submitKey));
    await tester.tap(find.byKey(RecruitPostForm.submitKey));
    await tester.pumpAndSettle();

    expect(posts.updates.single.teamTypes, {
      RecruitTeamType.active,
      RecruitTeamType.hobby,
    });
    expect(posts.updates.single.description, '처음 소개');
    expect(events, ['saved']);
    expect(find.byKey(RecruitPostCreateView.successNoticeKey), findsNothing);
    await tester.pump(RecruitPostCreateView.successNoticeDuration);
    expect(events, ['saved']);
  });

  testWidgets('마감된 공고는 폼 대신 안내를 보인다', (tester) async {
    await _pump(tester, _Posts(_post(closed: true)));

    expect(find.byKey(RecruitPostEditView.formKey), findsNothing);
    expect(find.byType(ErrorView), findsOneWidget);
  });

  testWidgets('없는 공고는 안내 후 공연 페이지로 돌아가게 한다', (tester) async {
    final events = await _pump(
      tester,
      _Posts(
        _post(),
        fetchError: const RecruitPostFailure(
          RecruitPostFailureReason.postMissing,
        ),
      ),
    );

    await tester.tap(
      find.descendant(
        of: find.byType(ErrorView),
        matching: find.byType(InkWell),
      ),
    );
    expect(events, ['close']);
  });
}
