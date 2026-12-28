import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_management_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/presentation/providers/concert_detail_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_management_providers.dart';
import 'package:highfive/features/performances/presentation/providers/concert_participants_providers.dart';
import 'package:highfive/features/performances/presentation/views/concert_detail_view.dart';
import 'package:highfive/features/performances/presentation/widgets/concert_page_header.dart';
import 'package:highfive/features/performances/presentation/widgets/recruit_post_load_sheet.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_detail.dart';
import 'package:highfive/features/recruitments/models/recruit_post_draft.dart';
import 'package:highfive/features/recruitments/models/recruit_post_editable.dart';
import 'package:highfive/features/recruitments/models/recruit_post_failure.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';
import 'package:highfive/features/recruitments/presentation/providers/recruit_post_providers.dart';
import 'package:highfive/features/recruitments/presentation/view_models/recruit_post_form_view_model.dart';
import 'package:highfive/features/recruitments/presentation/views/recruit_post_create_view.dart';
import 'package:highfive/features/recruitments/presentation/widgets/recruit_deadline_sheet.dart';
import 'package:highfive/features/recruitments/presentation/widgets/recruit_post_form.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_radius.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/theme/app_typography.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_icon.dart';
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
  Completer<int>? response;
  final drafts = <RecruitPostDraft>[];

  @override
  Future<int> create(int concertId, RecruitPostDraft draft) async {
    drafts.add(draft);
    if (error case final error?) throw error;
    if (response case final response?) return response.future;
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

class _Concerts extends FakeConcertRepository {
  _Concerts(this.posts);

  final _Posts posts;
  int reads = 0;
  Completer<ConcertDetail>? pending;

  @override
  Future<ConcertDetail> fetchDetail(int concertId) async {
    reads++;
    if (pending case final pending?) return pending.future;
    return posts.drafts.isEmpty
        ? _concert
        : _concert.copyWith(
            title: '등록 후 갱신된 공연',
            recruitment: FakeConcertRepository.sample.recruitment,
          );
  }
}

class _Navigation extends NavigatorObserver {
  final popped = <String?>[];

  @override
  void didPop(Route<Object?> route, Route<Object?>? previousRoute) {
    popped.add(route.settings.name);
    super.didPop(route, previousRoute);
  }
}

Future<({GoRouter router, _Posts posts, _Concerts concerts, _Navigation nav})>
_pumpRoute(WidgetTester tester, {bool direct = false}) async {
  final posts = _Posts();
  final concerts = _Concerts(posts);
  final nav = _Navigation();
  final router = GoRouter(
    initialLocation: direct ? AppRoutes.showRecruitNewOf('12') : AppRoutes.home,
    observers: [nav],
    routes: [
      GoRoute(
        path: AppRoutes.home,
        builder: (_, _) => const Scaffold(body: Text('Home')),
      ),
      GoRoute(
        path: AppRoutes.show,
        builder: (context, _) => ConcertDetailView(
          concertId: 12,
          onBack: () => context.pop(),
          onEdit: null,
          onCreateRecruitPost: () =>
              context.push<void>(AppRoutes.showRecruitNewOf('12')),
          clock: () => DateTime(2026, 11, 30),
        ),
      ),
      recruitPostCreateRoute(),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        concertRepositoryProvider.overrideWithValue(concerts),
        concertParticipantsRepositoryProvider.overrideWithValue(
          FakeConcertParticipantsRepository(),
        ),
        concertManagementRepositoryProvider.overrideWith(
          (ref) => FakeConcertManagementRepository(
            ref.watch(concertRepositoryProvider),
            ref.watch(concertParticipantsRepositoryProvider),
          ),
        ),
        recruitPostConcertRepositoryProvider.overrideWithValue(concerts),
        recruitPostRepositoryProvider.overrideWithValue(posts),
        recruitPostTodayProvider.overrideWithValue(
          () => DateTime(2026, 11, 30),
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.concertDark,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (!direct) {
    router.push<void>(AppRoutes.showOf('12'));
    await tester.pumpAndSettle();
    await _tap(tester, find.widgetWithText(AppButton, '모집 공고 올리기'));
    await _tap(tester, find.byKey(RecruitPostLoadSheet.loadKey));
  }
  return (router: router, posts: posts, concerts: concerts, nav: nav);
}

String _location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.last.matchedLocation;

Future<List<Object>> _pump(
  WidgetTester tester, {
  ConcertDetail? concert,
  FakeConcertRepository? concerts,
  _Posts? posts,
  double textScale = 1,
  VoidCallback? onPostCreated,
}) async {
  final events = <Object>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        recruitPostConcertRepositoryProvider.overrideWithValue(
          concerts ?? FakeConcertRepository(concerts: [concert ?? _concert]),
        ),
        recruitPostRepositoryProvider.overrideWithValue(posts ?? _Posts()),
        recruitPostTodayProvider.overrideWithValue(
          () => DateTime(2026, 11, 30),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.concertDark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: RecruitPostCreateView(
          concertId: 12,
          onClose: () => events.add('close'),
          onCreated: () => events.add('created'),
          onPostCreated: onPostCreated,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return events;
}

/// Pump the product interval, never an unrelated test delay.
Future<void> _finishNotice(WidgetTester tester) async {
  expect(find.byKey(RecruitPostCreateView.successNoticeKey), findsOneWidget);
  expect(find.byType(BottomSheet), findsNothing);
  await tester.pump(RecruitPostCreateView.successNoticeDuration);
  await tester.pumpAndSettle();
  expect(find.byKey(RecruitPostCreateView.successNoticeKey), findsNothing);
  expect(find.byType(BottomSheet), findsNothing);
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
  testWidgets('실제 작성 route의 성공 알림은 장식 없이 body1 토큰으로 그린다', (tester) async {
    await _pumpRoute(tester);
    await _fill(tester);
    await _tap(tester, find.byKey(RecruitPostForm.submitKey));

    final notice = find.byKey(RecruitPostCreateView.successNoticeKey);
    final richText = find.descendant(
      of: notice,
      matching: find.byType(RichText),
    );
    expect(richText, findsOneWidget);
    final paragraph = tester.renderObject<RenderParagraph>(richText);
    final span = paragraph.text as TextSpan;
    final style = span.style!;
    final body = AppTextStyles.standard.body1Regular;
    // 상속이 합쳐진 실제 렌더 문단을 검사해 기본 오류 장식의 유입을 잡는다.
    expect(paragraph.hasSize, isTrue);
    expect(paragraph.size.isEmpty, isFalse);
    expect(
      style.decoration ?? TextDecoration.none,
      TextDecoration.none,
      reason: paragraph.toStringDeep(),
    );
    expect(style.fontFamily, body.fontFamily);
    expect(style.fontSize, body.fontSize);
    expect(style.fontWeight, body.fontWeight);
    expect(style.height, body.height);
    expect(style.letterSpacing, body.letterSpacing);
    expect(style.color, AppColors.concertDark.statusPositive);
    await _finishNotice(tester);
  });

  testWidgets('작은 화면의 커서와 올리기 버튼을 보이고 성공 알림 뒤 한 번 복귀한다', (tester) async {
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
    expect(editable.widget.focusNode.hasFocus, isFalse);
    await _finishNotice(tester);
    expect(
      tester.getBottomRight(submit).dy,
      lessThanOrEqualTo(size.height - keyboard),
    );
    expect(events, ['created']);
    await tester.pump(RecruitPostCreateView.successNoticeDuration);
    await tester.pumpAndSettle();
    expect(events, ['created']);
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

  testWidgets('공고 소개 칸은 글이 길어지면 아래로 늘어난다', (tester) async {
    await _pump(tester);
    final field = find.byKey(RecruitPostForm.descriptionKey);
    await tester.ensureVisible(field);
    final empty = tester.getSize(field).height;

    await tester.enterText(
      find.descendant(of: field, matching: find.byType(EditableText)),
      List.filled(10, '합동공연 소개').join('\n'),
    );
    await tester.pumpAndSettle();

    expect(tester.getSize(field).height, greaterThan(empty));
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
    expect(find.byKey(RecruitPostCreateView.successNoticeKey), findsNothing);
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

  testWidgets('올리면 알림을 먼저 표시하고 시트 없이 공연 복귀를 한 번 알린다', (tester) async {
    final posts = _Posts();
    final events = await _pump(tester, posts: posts);
    await _fill(tester);

    await _tap(tester, find.byKey(RecruitPostForm.submitKey));

    expect(posts.drafts.single.deadline, DateTime(2026, 12, 5));
    expect(events, isEmpty);
    await _finishNotice(tester);
    expect(events, ['created']);
    await tester.pump(RecruitPostCreateView.successNoticeDuration);
    await tester.pumpAndSettle();
    expect(events, ['created']);
  });

  testWidgets('실패하면 입력값을 그대로 두고 다시 올릴 수 있다', (tester) async {
    final posts = _Posts(
      const RecruitPostFailure(RecruitPostFailureReason.failed),
    );
    final events = await _pump(tester, posts: posts);
    await _fill(tester);

    await _tap(tester, find.byKey(RecruitPostForm.submitKey));
    expect(find.byKey(RecruitPostCreateView.successNoticeKey), findsNothing);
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
    expect(find.byKey(RecruitPostCreateView.successNoticeKey), findsNothing);
    await tester.pump(RecruitPostCreateView.successNoticeDuration);
    expect(events, isEmpty);
  });

  testWidgets('검증된 생성 응답 뒤 알림을 겹치고 입력과 스크롤을 보존하며 연타를 막는다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(375, 812)
      ..viewPadding = const FakeViewPadding(top: 44, bottom: 34)
      ..padding = const FakeViewPadding(top: 44, bottom: 34);
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final posts = _Posts()..response = Completer<int>();
    final events = await _pump(tester, posts: posts);
    await _fill(tester);
    final form = tester.state(find.byKey(RecruitPostCreateView.formKey));
    final scroll = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(RecruitPostCreateView.formKey),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final offset = scroll.position.pixels;
    final formRect = tester.getRect(find.byKey(RecruitPostCreateView.formKey));
    await tester.tap(find.byKey(RecruitPostForm.submitKey));
    await tester.pump();
    await tester.tap(find.byKey(RecruitPostForm.submitKey));
    await tester.pump();
    expect(posts.drafts, hasLength(1));
    expect(find.byKey(RecruitPostCreateView.successNoticeKey), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
    posts.response!.complete(5);
    await tester.pumpAndSettle();
    final notice = find.byKey(RecruitPostCreateView.successNoticeKey);
    expect(notice, findsOneWidget);
    expect(tester.getRect(notice), const Rect.fromLTWH(20, 50, 335, 44));
    expect(tester.getRect(find.byKey(RecruitPostCreateView.formKey)), formRect);
    expect(tester.state(find.byKey(RecruitPostCreateView.formKey)), same(form));
    expect(scroll.position.pixels, offset);
    expect(find.text('함께해요'), findsOneWidget);
    final text = tester.widget<Text>(find.text('공고가 등록됐어요.'));
    expect(
      text.style,
      AppTextStyles.standard.body1Regular.copyWith(
        color: AppColors.concertDark.statusPositive,
      ),
    );
    final decoration =
        tester
                .widget<DecoratedBox>(
                  find
                      .descendant(
                        of: notice,
                        matching: find.byType(DecoratedBox),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration;
    expect(decoration.color, AppColors.concertDark.primaryTintSurface);
    expect(decoration.borderRadius, BorderRadius.circular(AppRadius.xl));
    final icon = tester.widget<AppIcon>(
      find.descendant(of: notice, matching: find.byType(AppIcon)),
    );
    expect(icon.icon, AppIcons.entryCheckCircle);
    expect(icon.size, 20);
    final slot = find.ancestor(
      of: find.descendant(of: notice, matching: find.byType(AppIcon)),
      matching: find.byWidgetPredicate(
        (widget) => widget is SizedBox && widget.child is Center,
      ),
    );
    expect(tester.getSize(slot), const Size(24, 24));
    expect(
      tester.getSemantics(notice),
      matchesSemantics(
        label: '공고가 등록됐어요.',
        isLiveRegion: true,
        textDirection: TextDirection.ltr,
      ),
    );
    semantics.dispose();
    final submit = tester.widget<AppButton>(
      find.byKey(RecruitPostForm.submitKey),
    );
    expect(submit.onPressed, isNull);
    await tester.tap(
      find.byKey(RecruitPostForm.submitKey),
      warnIfMissed: false,
    );
    await tester.tap(
      find.byKey(const ValueKey('recruitPostCreate_close')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(posts.drafts, hasLength(1));
    expect(events, isEmpty);
    await _finishNotice(tester);
    expect(events, ['created']);
  });

  testWidgets('같은 성공 콜백이 반복돼도 알림 시간을 연장하거나 복귀를 중복하지 않는다', (tester) async {
    final events = await _pump(tester);
    await _fill(tester);
    await _tap(tester, find.byKey(RecruitPostForm.submitKey));
    final form = tester.widget<RecruitPostForm>(
      find.byKey(RecruitPostCreateView.formKey),
    );
    final half = RecruitPostCreateView.successNoticeDuration ~/ 2;
    await tester.pump(half);
    form.onSaved(5);
    form.onSaved(5);
    await tester.pump();
    expect(events, isEmpty);
    expect(find.byKey(RecruitPostCreateView.successNoticeKey), findsOneWidget);
    await tester.pump(half);
    await tester.pumpAndSettle();
    expect(events, ['created']);
    form.onSaved(5);
    await tester.pump(RecruitPostCreateView.successNoticeDuration);
    expect(events, ['created']);
  });

  for (final manualBack in [false, true]) {
    testWidgets(
      '실제 작성 경로 ${manualBack ? '수동 복귀가 자동 복귀를 취소한다' : '알림 후 한 번 복귀하고 공연을 갱신한다'}',
      (tester) async {
        final flow = await _pumpRoute(tester);
        await _fill(tester);
        await _tap(tester, find.byKey(RecruitPostForm.submitKey));
        expect(_location(flow.router), AppRoutes.showRecruitNewOf('12'));
        expect(find.byType(BottomSheet), findsNothing);
        expect(
          find.byKey(RecruitPostCreateView.successNoticeKey),
          findsOneWidget,
        );
        final popsBefore = flow.nav.popped.length;
        final readsBefore = flow.concerts.reads;
        if (manualBack) {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        } else {
          await tester.pump(RecruitPostCreateView.successNoticeDuration);
          await tester.pumpAndSettle();
        }
        expect(_location(flow.router), AppRoutes.showOf('12'));
        expect(flow.nav.popped.length, popsBefore + 1);
        expect(flow.concerts.reads, readsBefore + 1);
        expect(flow.posts.drafts, hasLength(1));
        // 작성 진입 버튼까지 내렸던 공연 스크롤을 머리로 돌려 갱신 결과를 확인한다.
        await tester.ensureVisible(
          find.byType(ConcertPageHeader, skipOffstage: false),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ConcertPageHeader>(find.byType(ConcertPageHeader))
              .detail
              .title,
          '등록 후 갱신된 공연',
        );
        expect(find.byType(BottomSheet), findsNothing);
        await tester.pump(RecruitPostCreateView.successNoticeDuration);
        await tester.pumpAndSettle();
        expect(_location(flow.router), AppRoutes.showOf('12'));
        expect(flow.nav.popped.length, popsBefore + 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('직접 연 작성 주소도 알림 후 팀 모집 대신 공연 정보로 복귀한다', (tester) async {
    final flow = await _pumpRoute(tester, direct: true);
    await _fill(tester);
    await _tap(tester, find.byKey(RecruitPostForm.submitKey));
    expect(_location(flow.router), AppRoutes.showRecruitNewOf('12'));
    await tester.pump(RecruitPostCreateView.successNoticeDuration);
    await tester.pumpAndSettle();
    expect(_location(flow.router), AppRoutes.showOf('12'));
    expect(find.byType(BottomSheet), findsNothing);
    expect(flow.posts.drafts, hasLength(1));
  });

  testWidgets('다른 경로가 위에 있으면 이전 화면이 자동으로 pop하지 않는다', (tester) async {
    final flow = await _pumpRoute(tester, direct: true);
    await _fill(tester);
    await _tap(tester, find.byKey(RecruitPostForm.submitKey));
    flow.router.push<void>(AppRoutes.home);
    await tester.pumpAndSettle();
    final pops = flow.nav.popped.length;
    await tester.pump(RecruitPostCreateView.successNoticeDuration);
    await tester.pumpAndSettle();
    expect(_location(flow.router), AppRoutes.home);
    expect(flow.nav.popped, hasLength(pops));
    expect(tester.takeException(), isNull);
  });

  for (final completedBeforeCover in [false, true]) {
    testWidgets(
      '${completedBeforeCover ? '알림 중' : 'POST 중'} 다른 경로에 가려졌다 돌아와도 한 번 저장하고 닫을 수 있다',
      (tester) async {
        final flow = await _pumpRoute(tester);
        final response = Completer<int>();
        flow.posts.response = response;
        await _fill(tester);
        await tester.tap(find.byKey(RecruitPostForm.submitKey));
        await tester.pump();
        expect(flow.posts.drafts, hasLength(1));
        if (completedBeforeCover) {
          response.complete(5);
          await tester.pumpAndSettle();
          expect(
            find.byKey(RecruitPostCreateView.successNoticeKey),
            findsOneWidget,
          );
        }
        flow.router.push<void>(AppRoutes.home);
        await tester.pumpAndSettle();
        final popsBefore = flow.nav.popped.length;
        if (!completedBeforeCover) {
          response.complete(5);
          await tester.pumpAndSettle();
        }
        await tester.pump(RecruitPostCreateView.successNoticeDuration);
        await tester.pumpAndSettle();
        expect(_location(flow.router), AppRoutes.home);
        expect(flow.nav.popped, hasLength(popsBefore));
        expect(flow.posts.drafts, hasLength(1));

        flow.router.pop();
        await tester.pumpAndSettle();
        expect(_location(flow.router), AppRoutes.showRecruitNewOf('12'));
        expect(flow.nav.popped, hasLength(popsBefore + 1));
        expect(find.byKey(RecruitPostCreateView.formKey), findsOneWidget);
        expect(
          find.byKey(RecruitPostCreateView.successNoticeKey),
          findsNothing,
        );
        expect(
          tester
              .widget<AppButton>(find.byKey(RecruitPostForm.submitKey))
              .onPressed,
          isNull,
        );
        await tester.tap(find.byKey(RecruitPostForm.submitKey));
        await tester.pump(RecruitPostCreateView.successNoticeDuration);
        await tester.pumpAndSettle();
        expect(_location(flow.router), AppRoutes.showRecruitNewOf('12'));
        expect(flow.nav.popped, hasLength(popsBefore + 1));
        expect(flow.posts.drafts, hasLength(1));

        await tester.tap(find.byKey(const ValueKey('recruitPostCreate_close')));
        await tester.pumpAndSettle();
        expect(_location(flow.router), AppRoutes.showOf('12'));
        expect(flow.nav.popped, hasLength(popsBefore + 2));
        await tester.pump(RecruitPostCreateView.successNoticeDuration);
        await tester.pumpAndSettle();
        expect(_location(flow.router), AppRoutes.showOf('12'));
        expect(flow.nav.popped, hasLength(popsBefore + 2));
        expect(flow.posts.drafts, hasLength(1));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('큰 글자 알림은 자연 높이로 늘고 폼과 버튼은 그대로 남는다', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 812);
    addTearDown(tester.view.reset);
    await _pump(tester, textScale: 3);
    await _fill(tester);
    final submitRect = tester.getRect(find.byKey(RecruitPostForm.submitKey));
    await _tap(tester, find.byKey(RecruitPostForm.submitKey));
    final notice = find.byKey(RecruitPostCreateView.successNoticeKey);
    expect(tester.getSize(notice).height, greaterThan(44));
    expect(
      tester.getRect(find.text('공고가 등록됐어요.')).bottom,
      lessThanOrEqualTo(tester.getRect(notice).bottom),
    );
    expect(tester.getRect(find.byKey(RecruitPostForm.submitKey)), submitRect);
    expect(find.text('함께해요'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _finishNotice(tester);
  });

  testWidgets('알림 중 공연 재조회가 일어나도 성공 폼은 사라지지 않는다', (tester) async {
    final posts = _Posts();
    final concerts = _Concerts(posts);
    final events = await _pump(tester, posts: posts, concerts: concerts);
    await _fill(tester);
    await _tap(tester, find.byKey(RecruitPostForm.submitKey));
    final formState = tester.state(find.byKey(RecruitPostCreateView.formKey));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(RecruitPostCreateView)),
    );
    concerts.pending = Completer<ConcertDetail>();
    container.invalidate(recruitPostConcertProvider(12));
    await tester.pump();
    expect(
      tester.state(find.byKey(RecruitPostCreateView.formKey)),
      same(formState),
    );
    expect(find.byKey(RecruitPostCreateView.formKey), findsOneWidget);
    expect(find.text('함께해요'), findsOneWidget);
    concerts.pending!.complete(
      _concert.copyWith(recruitment: FakeConcertRepository.sample.recruitment),
    );
    await tester.pumpAndSettle();
    expect(
      tester.state(find.byKey(RecruitPostCreateView.formKey)),
      same(formState),
    );
    await _finishNotice(tester);
    expect(events, ['created']);
  });

  testWidgets('알림 중 세션의 폼이 초기화되면 이전 후속 동작을 취소한다', (tester) async {
    final events = await _pump(tester);
    await _fill(tester);
    await _tap(tester, find.byKey(RecruitPostForm.submitKey));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(RecruitPostCreateView)),
    );
    container.invalidate(recruitPostCreateProvider(12));
    await tester.pumpAndSettle();
    await tester.pump(RecruitPostCreateView.successNoticeDuration);
    await tester.pumpAndSettle();
    expect(find.byKey(RecruitPostCreateView.successNoticeKey), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
    expect(events, isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final (code, status, message) in [
    ('AUTH_005', 403, '이 공연에 참여한 팀만 볼 수 있어요.'),
    ('CONCERT_001', 404, '공연을 찾을 수 없어요. 삭제됐거나 주소가 바뀌었을 수 있어요.'),
  ]) {
    testWidgets('성공 알림 중 $code 응답은 이전 폼과 자동 복귀를 버리고 기존 오류로 안내한다', (
      tester,
    ) async {
      final posts = _Posts();
      final concerts = _Concerts(posts);
      final events = await _pump(tester, posts: posts, concerts: concerts);
      await _fill(tester);
      await _tap(tester, find.byKey(RecruitPostForm.submitKey));
      final oldForm = tester.widget<RecruitPostForm>(
        find.byKey(RecruitPostCreateView.formKey),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(RecruitPostCreateView)),
      );
      concerts.pending = Completer<ConcertDetail>();
      container.invalidate(recruitPostConcertProvider(12));
      await tester.pump();
      expect(
        find.byKey(RecruitPostCreateView.successNoticeKey),
        findsOneWidget,
      );
      expect(find.text('함께해요'), findsOneWidget);

      concerts.pending!.completeError(
        ApiException(statusCode: status, code: code),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ErrorView), findsOneWidget);
      final error = tester.widget<ErrorView>(find.byType(ErrorView));
      expect(error.message, message);
      expect(error.actionLabel, '공연 페이지로');
      expect(find.byKey(RecruitPostCreateView.formKey), findsNothing);
      expect(find.text('함께해요'), findsNothing);
      expect(find.byKey(RecruitPostCreateView.successNoticeKey), findsNothing);
      expect(events, isEmpty);

      // 이미 전달된 성공 콜백이 늦게 반복돼도 회수된 접근 권한을 덮을 수 없다.
      oldForm.onSaved(5);
      await tester.pump(RecruitPostCreateView.successNoticeDuration);
      await tester.pumpAndSettle();
      expect(events, isEmpty);
      expect(find.byType(ErrorView), findsOneWidget);
      expect(find.byKey(RecruitPostCreateView.formKey), findsNothing);
      expect(find.byKey(RecruitPostCreateView.successNoticeKey), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      expect(posts.drafts, hasLength(1));

      await tester.tap(
        find.descendant(
          of: find.byType(ErrorView),
          matching: find.byType(InkWell),
        ),
      );
      await tester.pumpAndSettle();
      expect(events, ['close']);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('처음 조회의 AUTH_005도 입력 대신 기존 접근 오류와 수동 복귀를 보인다', (tester) async {
    final events = await _pump(
      tester,
      concerts: FakeConcertRepository(
        concerts: [_concert],
        forbiddenConcertIds: {12},
      ),
    );
    final error = tester.widget<ErrorView>(find.byType(ErrorView));
    expect(error.message, '이 공연에 참여한 팀만 볼 수 있어요.');
    expect(error.actionLabel, '공연 페이지로');
    expect(find.byKey(RecruitPostCreateView.formKey), findsNothing);
    expect(find.byKey(RecruitPostCreateView.successNoticeKey), findsNothing);
    await tester.pump(RecruitPostCreateView.successNoticeDuration);
    expect(events, isEmpty);
    await tester.tap(
      find.descendant(
        of: find.byType(ErrorView),
        matching: find.byType(InkWell),
      ),
    );
    await tester.pumpAndSettle();
    expect(events, ['close']);
  });

  testWidgets('POST 중 세션이 바뀌면 늦은 성공도 알림과 자동 복귀를 만들지 않는다', (tester) async {
    final posts = _Posts()..response = Completer<int>();
    final events = await _pump(tester, posts: posts);
    await _fill(tester);
    await tester.tap(find.byKey(RecruitPostForm.submitKey));
    await tester.pump();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(RecruitPostCreateView)),
    );
    container.invalidate(recruitPostCreateProvider(12));
    await tester.pump();
    posts.response!.complete(5);
    await tester.pumpAndSettle();
    await tester.pump(RecruitPostCreateView.successNoticeDuration);
    expect(find.byKey(RecruitPostCreateView.successNoticeKey), findsNothing);
    expect(events, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('같은 화면 State의 공연 ID가 바뀌면 옛 성공 콜백과 타이머를 버린다', (tester) async {
    final selected = ValueNotifier<int>(12);
    addTearDown(selected.dispose);
    final events = <int>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          recruitPostConcertRepositoryProvider.overrideWithValue(
            FakeConcertRepository(
              concerts: [_concert, _concert.copyWith(concertId: 13)],
            ),
          ),
          recruitPostRepositoryProvider.overrideWithValue(_Posts()),
          recruitPostTodayProvider.overrideWithValue(
            () => DateTime(2026, 11, 30),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.concertDark,
          home: ValueListenableBuilder<int>(
            valueListenable: selected,
            builder: (_, id, _) => RecruitPostCreateView(
              concertId: id,
              onClose: () {},
              onCreated: () => events.add(id),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _fill(tester);
    await _tap(tester, find.byKey(RecruitPostForm.submitKey));
    final oldForm = tester.widget<RecruitPostForm>(
      find.byKey(RecruitPostCreateView.formKey),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(RecruitPostCreateView)),
    );
    final oldSession = container.listen(
      recruitPostCreateProvider(12),
      (_, _) {},
    );
    addTearDown(oldSession.close);
    selected.value = 13;
    await tester.pumpAndSettle();
    expect(container.read(recruitPostCreateProvider(12)).recruitPostId, 5);
    oldForm.onSaved(5);
    await tester.pump();
    expect(find.byKey(RecruitPostCreateView.successNoticeKey), findsNothing);
    await tester.pump(RecruitPostCreateView.successNoticeDuration);
    expect(events, isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final duringNotice in [false, true]) {
    testWidgets('화면 폐기 후 ${duringNotice ? '알림 타이머' : '늦은 POST'}는 동작하지 않는다', (
      tester,
    ) async {
      final posts = _Posts()..response = Completer<int>();
      final events = await _pump(tester, posts: posts);
      await _fill(tester);
      await tester.tap(find.byKey(RecruitPostForm.submitKey));
      await tester.pump();
      if (duringNotice) {
        posts.response!.complete(5);
        await tester.pumpAndSettle();
        expect(
          find.byKey(RecruitPostCreateView.successNoticeKey),
          findsOneWidget,
        );
      }
      await tester.pumpWidget(const SizedBox.shrink());
      if (!duringNotice) posts.response!.complete(5);
      await tester.pump(RecruitPostCreateView.successNoticeDuration);
      await tester.pumpAndSettle();
      expect(events, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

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

  testWidgets('생성이 확정되면 닫기를 기다리지 않고 한 번만 알린다', (tester) async {
    var confirmed = 0;
    final events = await _pump(tester, onPostCreated: () => confirmed++);
    await _fill(tester);
    await _tap(tester, find.byKey(RecruitPostForm.submitKey));

    expect(confirmed, 1);
    expect(events, isEmpty);
    await _finishNotice(tester);
    expect(confirmed, 1);
    expect(events, ['created']);
    await tester.pump(RecruitPostCreateView.successNoticeDuration);
    await tester.pumpAndSettle();
    expect(confirmed, 1);
    expect(events, ['created']);
  });

  testWidgets('성공 알림 중 화면을 떠나도 확정 알림은 이미 한 번 갔고 닫기는 부르지 않는다', (tester) async {
    var confirmed = 0;
    final events = await _pump(tester, onPostCreated: () => confirmed++);
    await _fill(tester);
    await _tap(tester, find.byKey(RecruitPostForm.submitKey));
    expect(confirmed, 1);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(RecruitPostCreateView.successNoticeDuration);
    await tester.pumpAndSettle();

    expect(confirmed, 1);
    expect(events, isEmpty);
  });
}
