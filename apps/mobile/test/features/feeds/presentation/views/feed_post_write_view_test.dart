import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/widgets/app_icon.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/features/feeds/models/feed_post.dart';
import 'package:highfive/shared/widgets/app_chip.dart';
import 'package:highfive/core/sdk/photo_picker.dart';
import 'package:highfive/features/feeds/models/feed_failure.dart';
import 'package:highfive/features/feeds/models/feed_post_draft.dart';
import 'package:highfive/features/feeds/presentation/providers/feed_providers.dart';
import 'package:highfive/features/feeds/presentation/views/feed_post_write_view.dart';
import 'package:highfive/features/feeds/presentation/widgets/feed_post_form.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/fake_concert_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/photo_source_sheet.dart';

import '../../../../helpers/fake_feed_photos.dart';
import '../../../../helpers/fake_feed_repository.dart';

const _concertId = 12;

Future<List<String>> _pump(
  WidgetTester tester,
  FakeFeedRepository repository, {
  bool isHostLeader = false,
  int? feedId,
  FakePhotoPicker? picker,
  FakePhotoUploads? uploads,
  List<FeedBand>? myBands,
}) async {
  final events = <String>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        feedRepositoryProvider.overrideWithValue(repository),
        if (picker != null) feedPhotoPickerProvider.overrideWithValue(picker),
        if (uploads != null)
          feedUploadRepositoryProvider.overrideWithValue(uploads),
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
        if (myBands != null)
          feedWriterProvider(_concertId)
              .overrideWith((ref) async => FeedWriter(bands: myBands)),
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
  testWidgets('좁은 화면에서 긴 글을 입력할 때 마지막 줄과 저장 버튼이 키보드 위에 보인다', (tester) async {
    await _pump(tester, FakeFeedRepository([]), isHostLeader: true);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(404, 568)
      ..padding = const FakeViewPadding(top: 32, right: 84, bottom: 34)
      ..viewPadding = const FakeViewPadding(top: 32, right: 84, bottom: 34);
    addTearDown(tester.view.reset);

    await tester.pumpAndSettle();
    final area = find.byKey(FeedPostForm.bodyKey);
    await tester.ensureVisible(area);
    await tester.pumpAndSettle();
    final edit = find.descendant(of: area, matching: find.byType(EditableText));
    await tester.showKeyboard(edit);

    tester.view
      ..padding = const FakeViewPadding(top: 32, right: 84)
      ..viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();

    await tester.enterText(edit, List.filled(22, '리허설').join('\n'));
    await tester.pumpAndSettle();
    final editable = tester.state<EditableTextState>(edit);
    final render = editable.renderEditable;
    final local = render.getLocalRectForCaret(
      editable.textEditingValue.selection.extent,
    );
    final caret = local.shift(render.localToGlobal(Offset.zero));
    final button = find.byKey(FeedPostWriteView.submitKey);
    expect(button.hitTestable(), findsOneWidget);
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(568 - 320));
    // 폼의 세로 스크롤 영역 (본문 칸을 감싼 가장 가까운 스크롤).
    final viewport = tester.getRect(
      find.ancestor(of: area, matching: find.byType(Scrollable)).first,
    );
    expect(caret.top, greaterThanOrEqualTo(viewport.top));
    expect(caret.bottom, lessThanOrEqualTo(viewport.bottom));
    expect(caret.right, lessThanOrEqualTo(404 - 84));
  });

  testWidgets('글 작성 중 왼쪽으로 옮겨진 안전 영역에 맞춰 입력 폭을 조절한다', (tester) async {
    addTearDown(tester.view.reset);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678)
      ..viewPadding = const FakeViewPadding(right: 84, bottom: 34)
      ..padding = const FakeViewPadding(right: 84, bottom: 34);
    await _pump(tester, FakeFeedRepository([]));
    final title = find.byKey(FeedPostForm.titleKey);
    expect(tester.getRect(title).right, 466 - 84 - AppSpacing.x5);
    tester.view
      ..viewPadding = const FakeViewPadding(left: 84, bottom: 34)
      ..padding = const FakeViewPadding(left: 84, bottom: 34);
    await tester.pumpAndSettle();
    expect(tester.getRect(title).left, 84 + AppSpacing.x5);
    expect(tester.getRect(title).right, 466 - AppSpacing.x5);
  });

  testWidgets('대표자가 아닌 팀원도 공지 스위치가 있다 (QA: 누구나 공지)', (tester) async {
    await _pump(tester, FakeFeedRepository([]));
    expect(find.byKey(FeedPostForm.noticeKey), findsOneWidget);
    expect(find.text('글쓰기'), findsOneWidget);
    // Figma 높이(180)에서 시작한다. 안내·글이 더 길면 늘어난다 (app_text_area_test).
    expect(tester.getSize(find.byKey(FeedPostForm.bodyKey)).height, 180);
  });

  testWidgets('제목과 본문을 채워야 올리기가 켜지고, 올리면 닫힌다', (tester) async {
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

  testWidgets('낮은 화면에서 링크 첨부 버튼을 키보드 위로 스크롤해 누를 수 있다', (tester) async {
    addTearDown(tester.view.reset);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 430)
      ..viewPadding = const FakeViewPadding(right: 84, bottom: 34)
      ..padding = const FakeViewPadding(right: 84, bottom: 34);
    await _pump(tester, FakeFeedRepository([]));
    final addLink = find.byKey(FeedPostForm.addLinkKey);
    await tester.scrollUntilVisible(
      addLink,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(tester, addLink);
    await _tap(tester, find.byKey(FeedPostForm.addLinkRowKey));
    final input = find.byKey(FeedPostForm.linkInputKey);
    final submit = find.byKey(FeedPostForm.linkSubmitKey);
    await tester.enterText(input, 'https://example.test/rehearsal');
    tester.view
      ..padding = const FakeViewPadding(right: 84)
      ..viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    expect(tester.getRect(submit).right, lessThanOrEqualTo(466 - 84));
    expect(tester.getRect(submit).bottom, lessThanOrEqualTo(430 - 260));
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(input, findsNothing);
  });

  Future<void> addLinkInDialog(WidgetTester tester, String url) async {
    await _tap(tester, find.byKey(FeedPostForm.addLinkRowKey));
    await tester.enterText(find.byKey(FeedPostForm.linkInputKey), url);
    await tester.pump();
    await _tap(tester, find.byKey(FeedPostForm.linkSubmitKey));
  }

  testWidgets('링크 첨부를 펴고 링크 추가 창에서 5개까지 붙이고 뺄 수 있다 (Figma 3507:125547)', (
    tester,
  ) async {
    await _pump(tester, FakeFeedRepository([]));
    expect(find.byKey(FeedPostForm.addLinkRowKey), findsNothing);

    await _tap(tester, find.byKey(FeedPostForm.addLinkKey));
    await _tap(tester, find.byKey(FeedPostForm.addLinkRowKey));
    // 뒤 화면을 어둡게 덮는 창으로 받는다.
    final barrier = tester.widget<ModalBarrier>(find.byType(ModalBarrier).last);
    expect(barrier.color, AppColors.light.materialDimmer);
    expect(
      tester
          .widget<AppButton>(find.byKey(FeedPostForm.linkSubmitKey))
          .onPressed,
      isNull,
      reason: '빈 주소면 추가가 꺼져 있다',
    );
    await tester.enterText(
      find.byKey(FeedPostForm.linkInputKey),
      'youtube.com/watch?v=rehearsal',
    );
    await tester.pump();
    await _tap(tester, find.byKey(FeedPostForm.linkSubmitKey));
    expect(find.byKey(FeedPostForm.linkInputKey), findsNothing);
    expect(find.text('youtube.com/watch?v=rehearsal'), findsOneWidget);

    for (var i = 1; i < FeedPostDraft.linkMaxCount; i++) {
      await addLinkInDialog(tester, 'https://x$i');
    }
    expect(find.byKey(FeedPostForm.linkFieldKey(4)), findsOneWidget);
    // 5개면 링크 추가가 없다 (Figma 3479:120098).
    expect(find.byKey(FeedPostForm.addLinkRowKey), findsNothing);

    await _tap(tester, find.byKey(FeedPostForm.linkRemoveKey(0)));
    expect(find.text('youtube.com/watch?v=rehearsal'), findsNothing);
    expect(find.byKey(FeedPostForm.addLinkRowKey), findsOneWidget);
  });

  testWidgets('링크 추가 창에서 취소하면 붙이지 않는다', (tester) async {
    await _pump(tester, FakeFeedRepository([]));
    await _tap(tester, find.byKey(FeedPostForm.addLinkKey));
    await _tap(tester, find.byKey(FeedPostForm.addLinkRowKey));
    await tester.enterText(
      find.byKey(FeedPostForm.linkInputKey),
      'https://a.b',
    );
    await _tap(tester, find.text('취소'));
    expect(find.byKey(FeedPostForm.linkInputKey), findsNothing);
    expect(find.byKey(FeedPostForm.linkFieldKey(0)), findsNothing);
  });

  testWidgets('링크 첨부 머리줄을 다시 누르면 접힌다', (tester) async {
    await _pump(tester, FakeFeedRepository([]));
    await _tap(tester, find.byKey(FeedPostForm.addLinkKey));
    await addLinkInDialog(tester, 'https://a.b');
    expect(find.text('https://a.b'), findsOneWidget);

    await _tap(tester, find.byKey(FeedPostForm.addLinkKey));
    expect(find.text('https://a.b'), findsNothing);
    expect(find.byKey(FeedPostForm.addLinkRowKey), findsNothing);
  });

  testWidgets('앨범에서 고른 사진을 폼에 보이고 글과 함께 올린다', (tester) async {
    final repository = FakeFeedRepository([]);
    final picker = FakePhotoPicker()
      ..next = (_) async => pickedPhotoSample('rehearsal');
    final uploads = FakePhotoUploads();
    final events = await _pump(
      tester,
      repository,
      picker: picker,
      uploads: uploads,
    );
    await tester.enterText(find.byKey(FeedPostForm.titleKey), '리허설 공지');
    await tester.enterText(
      find.descendant(
        of: find.byKey(FeedPostForm.bodyKey),
        matching: find.byType(TextField),
      ),
      '토요일 3시',
    );
    final photos = [
      for (var i = 0; i < 2; i++) find.byKey(ValueKey('feedPostForm_photo_$i')),
    ];
    for (final photo in photos) {
      await _tap(tester, find.byKey(FeedPostForm.addPhotoKey));
      await _tap(tester, find.byKey(photoAlbumKey));
      expect(photo, findsOneWidget);
    }
    expect(picker.sources, [PhotoSource.album, PhotoSource.album]);
    await _tap(tester, find.bySemanticsLabel('사진 빼기').last);
    expect(photos.last, findsNothing);

    await _tap(tester, find.byKey(FeedPostWriteView.submitKey));

    expect(uploads.uploaded, hasLength(1));
    expect(
      repository.lastDraft!.images.single.fileKey,
      FakePhotoUploads.keyOf('/qa/rehearsal.jpg'),
    );
    expect(events, ['close']);
  });

  testWidgets('용량이 큰 사진은 붙이지 않고 다시 고르게 한다', (tester) async {
    final picker = FakePhotoPicker()
      ..next = (_) async =>
          pickedPhotoSample('big', sizeBytes: FeedPostDraft.photoMaxBytes + 1);
    await _pump(tester, FakeFeedRepository([]), picker: picker);
    await _tap(tester, find.byKey(FeedPostForm.addPhotoKey));
    await _tap(tester, find.byKey(photoCameraKey));
    expect(find.byKey(const ValueKey('feedPostForm_photo_0')), findsNothing);

    picker.next = (_) async => pickedPhotoSample('small');
    await _tap(tester, find.text('다시 고르기'));
    await _tap(tester, find.byKey(photoAlbumKey));
    expect(find.byKey(const ValueKey('feedPostForm_photo_0')), findsOneWidget);
    expect(picker.sources, [PhotoSource.camera, PhotoSource.album]);
  });

  testWidgets('파일 첨부 없이 링크 첨부만 있다 (QA)', (tester) async {
    await _pump(tester, FakeFeedRepository([]));
    expect(find.byKey(FeedPostForm.addLinkKey), findsOneWidget);
    expect(find.text('파일 첨부'), findsNothing);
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

  testWidgets('제목 없이 본문만 쓰면 올리지 않는다', (tester) async {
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

    expect(repository.calls, isEmpty);
  });

  testWidgets('폼은 제목 → 사진 → 공개 대상 → 공지 → 내용 → 첨부 순서다 (Figma 3479:114965)', (
    tester,
  ) async {
    await _pump(tester, FakeFeedRepository([]), isHostLeader: true);
    double top(Key key) => tester.getTopLeft(find.byKey(key)).dy;

    final order = [
      FeedPostForm.titleKey,
      FeedPostForm.addPhotoKey,
      FeedPostForm.visibilityKey(FeedVisibility.all),
      FeedPostForm.noticeKey,
      FeedPostForm.bodyKey,
      FeedPostForm.addLinkKey,
    ];
    for (var i = 1; i < order.length; i++) {
      expect(top(order[i]), greaterThan(top(order[i - 1])), reason: '$i');
    }
  });

  testWidgets('두 팀에 속하면 우리 팀만에서 보일 팀을 고를 수 있다 (Figma 3479:114845)', (
    tester,
  ) async {
    await _pump(
      tester,
      FakeFeedRepository([]),
      myBands: const [
        FeedBand(bandId: 1, name: '소음공장'),
        FeedBand(bandId: 2, name: '오프비트'),
      ],
    );
    expect(find.byKey(FeedPostForm.bandKey(1)), findsNothing);

    await _tap(
      tester,
      find.byKey(FeedPostForm.visibilityKey(FeedVisibility.team)),
    );
    AppChip chip(int bandId) =>
        tester.widget<AppChip>(find.byKey(FeedPostForm.bandKey(bandId)));
    expect(chip(1).selected, isTrue);
    expect(chip(2).selected, isTrue);

    await _tap(tester, find.byKey(FeedPostForm.bandKey(2)));

    expect(chip(1).selected, isTrue);
    expect(chip(2).selected, isFalse);
  });

  testWidgets('한 팀만 속하면 우리 팀만에서도 팀 고르기가 없다', (tester) async {
    await _pump(
      tester,
      FakeFeedRepository([]),
      myBands: const [FeedBand(bandId: 1, name: '소음공장')],
    );

    await _tap(
      tester,
      find.byKey(FeedPostForm.visibilityKey(FeedVisibility.team)),
    );

    expect(find.byKey(FeedPostForm.bandKey(1)), findsNothing);
  });

  testWidgets('서버가 금지어로 막으면 연두 경고 안내를 띄운다 (Figma 3104:59109)', (tester) async {
    final repository = FakeFeedRepository([])
      ..failure = const FeedFailure(
        FeedFailureReason.invalid,
        serverReasons: {FeedPostField.body: '사용할 수 없는 단어가 포함돼 있어요'},
      );
    await _pump(tester, repository);
    await tester.enterText(find.byKey(FeedPostForm.titleKey), '리허설');
    await tester.enterText(
      find.descendant(
        of: find.byKey(FeedPostForm.bodyKey),
        matching: find.byType(EditableText),
      ),
      '3시',
    );
    await tester.pump();

    await _tap(tester, find.byKey(FeedPostWriteView.submitKey));

    final notice = tester.widget<AppNotice>(find.byType(AppNotice));
    const colors = AppColors.light;
    expect(notice.backgroundColor, colors.primaryTintSurface);
    expect(notice.foregroundColor, colors.statusPositive);
    expect(
      find.descendant(
        of: find.byType(AppNotice),
        matching: find.byWidgetPredicate(
          (w) => w is AppIcon && w.icon == AppIcons.alertFilled,
        ),
      ),
      findsOneWidget,
    );
  });
}
