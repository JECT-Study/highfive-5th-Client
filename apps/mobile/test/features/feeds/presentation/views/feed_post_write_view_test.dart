import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/feeds/models/feed_failure.dart';
import 'package:highfive/features/feeds/models/feed_post_draft.dart';
import 'package:highfive/features/feeds/presentation/providers/feed_providers.dart';
import 'package:highfive/features/feeds/presentation/views/feed_post_write_view.dart';
import 'package:highfive/features/feeds/presentation/widgets/feed_post_form.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/shared/theme/app_theme.dart';

import '../../../../helpers/fake_feed_repository.dart';

const _concertId = 12;

Future<List<String>> _pump(
  WidgetTester tester,
  FakeFeedRepository repository, {
  bool isHostLeader = false,
  int? feedId,
}) async {
  final events = <String>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        feedRepositoryProvider.overrideWithValue(repository),
        feedConcertRepositoryProvider.overrideWithValue(
          FakeConcertRepository(
            concerts: [
              FakeConcertRepository.sample.copyWith(
                myPermissions: ConcertPermissions(
                  isHostLeader: isHostLeader,
                  isTeamLeader: isHostLeader,
                ),
              ),
            ],
          ),
        ),
        feedParticipantsRepositoryProvider.overrideWithValue(
          FakeConcertParticipantsRepository(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: FeedPostWriteView(
          concertId: _concertId,
          feedId: feedId,
          onClose: () => events.add('close'),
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

void main() {
  testWidgets('팀원은 공지 스위치가 없다', (tester) async {
    await _pump(tester, FakeFeedRepository([]));
    expect(find.byKey(FeedPostForm.noticeKey), findsNothing);
    expect(find.text('글쓰기'), findsOneWidget);
    // Figma 높이(180)에서 시작한다. 안내·글이 더 길면 늘어난다 (app_text_area_test).
    expect(tester.getSize(find.byKey(FeedPostForm.bodyKey)).height, 180);
  });

  testWidgets('본문을 채워야 올리기가 켜지고, 올리면 닫힌다', (tester) async {
    final repository = FakeFeedRepository([]);
    final events = await _pump(tester, repository, isHostLeader: true);

    await _tap(tester, find.byKey(FeedPostWriteView.submitKey));
    expect(repository.calls, isEmpty);

    await tester.enterText(find.byKey(FeedPostForm.titleKey), '리허설 공지');
    await tester.enterText(
      find.descendant(
        of: find.byKey(FeedPostForm.bodyKey),
        matching: find.byType(TextField),
      ),
      '토요일 3시',
    );
    await _tap(tester, find.byKey(FeedPostForm.noticeKey));
    await _tap(
      tester,
      find.byKey(FeedPostForm.visibilityKey(FeedVisibility.team)),
    );
    await _tap(tester, find.byKey(FeedPostWriteView.submitKey));

    expect(repository.calls, ['create']);
    expect(repository.lastDraft!.isNotice, isTrue);
    expect(repository.lastDraft!.visibility, FeedVisibility.team);
    // 공연 12의 내 밴드는 3(새벽세시) 하나다.
    expect(repository.lastDraft!.bandIds, {3});
    expect(events, ['close']);
  });

  testWidgets('링크를 붙이고 뺄 수 있다', (tester) async {
    await _pump(tester, FakeFeedRepository([]));

    await _tap(tester, find.byKey(FeedPostForm.addLinkKey));
    await tester.enterText(
      find.byKey(const ValueKey('feedPostForm_linkInput')),
      'youtube.com/watch?v=rehearsal',
    );
    await tester.pump();
    await _tap(tester, find.byKey(const ValueKey('feedPostForm_linkSubmit')));
    expect(find.text('youtube.com/watch?v=rehearsal'), findsOneWidget);

    await _tap(tester, find.byTooltip('링크 빼기'));
    expect(find.text('youtube.com/watch?v=rehearsal'), findsNothing);
  });

  testWidgets('사진·파일 첨부는 준비 중이라고 알린다', (tester) async {
    await _pump(tester, FakeFeedRepository([]));
    await _tap(tester, find.byKey(FeedPostForm.addPhotoKey));
    expect(find.text('사진 첨부는 준비 중이에요.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(FeedPostForm.addFileKey));
    expect(find.textContaining('파일 첨부는 준비 중이에요.'), findsOneWidget);
  });

  testWidgets('실패하면 안내하고 입력값을 남긴다', (tester) async {
    final repository = FakeFeedRepository([])
      ..failure = const FeedFailure(FeedFailureReason.failed);
    final events = await _pump(tester, repository);

    await tester.enterText(find.byKey(FeedPostForm.titleKey), '리허설 공지');
    await tester.enterText(
      find.descendant(
        of: find.byKey(FeedPostForm.bodyKey),
        matching: find.byType(TextField),
      ),
      '토요일 3시',
    );
    await _tap(tester, find.byKey(FeedPostWriteView.submitKey));

    expect(find.text('글을 올리지 못했어요'), findsOneWidget);
    await _tap(tester, find.text('확인'));
    expect(find.text('리허설 공지'), findsOneWidget);
    expect(events, isEmpty);
  });

  testWidgets('수정은 글 값으로 채우고 저장하면 그 글을 바꾼다', (tester) async {
    final repository = FakeFeedRepository([feedPostSample(2)]);
    final events = await _pump(tester, repository, feedId: 2);

    expect(find.text('글 수정'), findsOneWidget);
    expect(find.text('제목 2'), findsOneWidget);
    await tester.enterText(find.byKey(FeedPostForm.titleKey), '새 제목');
    await _tap(tester, find.byKey(FeedPostWriteView.submitKey));

    expect(repository.calls, ['update 2']);
    expect(events, ['close']);
  });

  testWidgets('남의 글은 고칠 수 없다', (tester) async {
    await _pump(
      tester,
      FakeFeedRepository([feedPostSample(2, mine: false)]),
      feedId: 2,
    );
    expect(find.text('고칠 수 있는 글을 찾지 못했어요.'), findsOneWidget);
  });

  testWidgets('제목 없이 본문만 써도 올린다', (tester) async {
    final repository = FakeFeedRepository([]);
    await _pump(tester, repository);

    await tester.enterText(
      find.descendant(
        of: find.byKey(FeedPostForm.bodyKey),
        matching: find.byType(TextField),
      ),
      '토요일 3시',
    );
    await _tap(tester, find.byKey(FeedPostWriteView.submitKey));

    expect(repository.calls, ['create']);
    expect(repository.lastDraft!.title, isEmpty);
  });
}
