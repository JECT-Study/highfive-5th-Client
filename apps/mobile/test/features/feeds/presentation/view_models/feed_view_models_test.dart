import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/sdk/photo_pick_problem.dart';
import 'package:highfive/core/sdk/photo_picker.dart';
import 'package:highfive/features/feeds/data/repositories/feed_repository.dart';
import 'package:highfive/features/feeds/models/feed_failure.dart';
import 'package:highfive/features/feeds/models/feed_post.dart';
import 'package:highfive/features/feeds/models/feed_post_draft.dart';
import 'package:highfive/features/feeds/presentation/providers/feed_providers.dart';
import 'package:highfive/features/feeds/presentation/view_models/feed_list_view_model.dart';
import 'package:highfive/features/feeds/presentation/view_models/feed_notice_list_view_model.dart';
import 'package:highfive/features/feeds/presentation/view_models/feed_post_form_view_model.dart';
import 'package:highfive/features/uploads/models/upload_failure.dart';
import 'package:highfive/features/uploads/models/upload_purpose.dart';

import '../../../../helpers/fake_feed_photos.dart';
import '../../../../helpers/fake_feed_repository.dart';

const _concertId = feedSampleConcertId;
const _myBands = [
  FeedBand(bandId: 7, name: '오프비트'),
  FeedBand(bandId: 9, name: '소음공장'),
];

ProviderContainer _container(
  FakeFeedRepository repository, {
  FakePhotoPicker? picker,
  FakePhotoUploads? uploads,
}) {
  final container = ProviderContainer(
    overrides: [
      feedRepositoryProvider.overrideWithValue(repository),
      if (picker != null) feedPhotoPickerProvider.overrideWithValue(picker),
      if (uploads != null)
        feedUploadRepositoryProvider.overrideWithValue(uploads),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

List<int> _ids(List<FeedPost>? posts) => [
  for (final post in posts ?? const <FeedPost>[]) post.feedId,
];

void main() {
  group('피드 목록', () {
    test('공지는 위 공지사항(최신 2개)에, 나머지는 피드에 서버 순서대로 둔다', () async {
      final repository = FakeFeedRepository([
        feedPostSample(1, notice: true),
        feedPostSample(2),
        feedPostSample(3, visibility: FeedVisibility.team),
        feedPostSample(4, notice: true),
        feedPostSample(5, notice: true),
      ]);
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();

      final state = container.read(provider);
      expect(_ids(state.notices), [5, 4]);
      expect(state.hasMoreNotices, isTrue);
      expect(_ids(state.posts), [3, 2]);
      expect(
        repository.reads,
        containsAll(['feed ALL LATEST 1', 'notices ALL 1 2']),
      );
    });

    test('칩·정렬을 바꾸면 그 조건으로 처음부터 다시 읽는다', () async {
      final repository = FakeFeedRepository([
        feedPostSample(1, notice: true, visibility: FeedVisibility.team),
        feedPostSample(2),
        feedPostSample(3, visibility: FeedVisibility.team),
        feedPostSample(4),
      ]);
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();
      final notifier = container.read(provider.notifier);

      notifier.selectScope(FeedScope.team);
      expect(container.read(provider).posts, isNull);
      await _settle();
      expect(_ids(container.read(provider).posts), [3]);
      expect(_ids(container.read(provider).notices), [1]);

      notifier
        ..selectScope(FeedScope.all)
        ..selectSort(FeedSort.oldest);
      await _settle();
      expect(_ids(container.read(provider).posts), [2, 3, 4]);
      expect(repository.reads.last, 'feed ALL OLDEST 1');
    });

    test('칩을 바꾸기 전에 보낸 요청이 늦게 와도 새 목록을 덮지 않는다', () async {
      final repository = FakeFeedRepository([
        feedPostSample(2),
        feedPostSample(3, visibility: FeedVisibility.team),
      ])..readGate = Completer();
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();

      final gate = repository.readGate!;
      repository.readGate = null;
      container.read(provider.notifier).selectScope(FeedScope.team);
      await _settle();
      expect(_ids(container.read(provider).posts), [3]);

      gate.complete();
      await _settle();
      expect(_ids(container.read(provider).posts), [3]);
    });

    test('끝에 닿으면 다음 페이지를 붙이고, 실패하면 더 불러오기로만 다시 읽는다', () async {
      final repository = FakeFeedRepository([
        for (var id = 1; id <= 5; id++) feedPostSample(id),
      ], pageSize: 2);
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();
      final notifier = container.read(provider.notifier);
      expect(_ids(container.read(provider).posts), [5, 4]);

      await notifier.loadMore();
      expect(_ids(container.read(provider).posts), [5, 4, 3, 2]);

      repository.readFailure = const FeedFailure(FeedFailureReason.failed);
      await notifier.loadMore();
      expect(container.read(provider).loadMoreFailed, isTrue);
      await notifier.loadMore();
      expect(
        repository.reads.where((call) => call.startsWith('feed')),
        hasLength(3),
      );

      repository.readFailure = null;
      await notifier.retryLoadMore();
      final state = container.read(provider);
      expect(_ids(state.posts), [5, 4, 3, 2, 1]);
      expect(state.hasNext, isFalse);
      expect(state.loadMoreFailed, isFalse);
    });

    test('처음 읽기가 실패하면 다시 시도할 수 있다', () async {
      final repository = FakeFeedRepository([feedPostSample(2)])
        ..readFailure = const FeedFailure(FeedFailureReason.failed);
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();
      expect(container.read(provider).loadFailed, isTrue);
      expect(container.read(provider).posts, isNull);

      repository.readFailure = null;
      await container.read(provider.notifier).reload();
      expect(_ids(container.read(provider).posts), [2]);
      expect(container.read(provider).loadFailed, isFalse);
    });

    test('하트는 바로 바뀌어 보이고 응답 수로 맞춘다. 요청 중엔 다시 보내지 않는다', () async {
      final repository = FakeFeedRepository([feedPostSample(2, reactions: 3)])
        ..gate = Completer();
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();
      final notifier = container.read(provider.notifier);

      final post = container.read(provider).posts!.single;
      final first = notifier.toggleReaction(post);
      expect(container.read(provider).posts!.single.reacted, isTrue);
      expect(container.read(provider).posts!.single.reactionCount, 4);
      await notifier.toggleReaction(container.read(provider).posts!.single);
      repository.gate!.complete();
      await first;

      expect(repository.calls.last, 'reaction 2 true');
      expect(container.read(provider).posts!.single.reactionCount, 10);
    });

    test('하트가 실패하면 되돌리고 이유를 남긴다', () async {
      final repository = FakeFeedRepository([feedPostSample(2, reactions: 3)])
        ..failure = const FeedFailure(FeedFailureReason.forbidden);
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();

      await container
          .read(provider.notifier)
          .toggleReaction(container.read(provider).posts!.single);

      final state = container.read(provider);
      expect(state.posts!.single.reacted, isFalse);
      expect(state.posts!.single.reactionCount, 3);
      expect(state.failure, FeedFailureReason.forbidden);
      container.read(provider.notifier).acknowledge();
      expect(container.read(provider).failure, isNull);
    });

    test('공지로 올리면 상세 값을 그대로 보내고, 삭제하면 다시 읽는다', () async {
      final repository = FakeFeedRepository([
        feedPostSample(
          2,
          body: '긴 본문' * 40,
          linkUrls: const ['https://a.b'],
          images: const [FeedImage(fileKey: 'k1', url: 'https://img/1')],
        ),
      ]);
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();
      final notifier = container.read(provider.notifier);

      await notifier.setNotice(
        container.read(provider).posts!.single,
        notice: true,
      );
      await _settle();
      // 목록 글은 본문이 잘려 있어 상세를 읽고 나머지 값을 그대로 보낸다.
      expect(repository.reads, contains('detail 2'));
      expect(repository.calls, ['update 2']);
      expect(repository.lastDraft!.body, '긴 본문' * 40);
      expect(repository.lastDraft!.images.single.fileKey, 'k1');
      expect(repository.lastDraft!.linkUrls, ['https://a.b']);
      expect(_ids(container.read(provider).notices), [2]);
      expect(container.read(provider).posts, isEmpty);

      await notifier.delete(container.read(provider).notices.single);
      await _settle();
      expect(container.read(provider).notices, isEmpty);
    });

    test('이미 지워진 글이면 목록에서 뺀다', () async {
      final repository = FakeFeedRepository([feedPostSample(2)])
        ..failure = const FeedFailure(FeedFailureReason.postMissing);
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();

      await container
          .read(provider.notifier)
          .delete(container.read(provider).posts!.single);

      expect(container.read(provider).posts, isEmpty);
      expect(container.read(provider).failure, FeedFailureReason.postMissing);
    });

    test('다른 화면에서 댓글을 달거나 지우면 그 카드의 댓글 수만 고친다', () async {
      final repository = FakeFeedRepository([
        feedPostSample(2, comments: 1),
        feedPostSample(3),
      ]);
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();
      final reads = repository.reads.length;

      repository
        ..emit(const FeedCommentsChanged(_concertId, 2, 1))
        ..emit(const FeedCommentsChanged(_concertId, 3, -1))
        // 다른 공연의 변경은 듣지 않는다.
        ..emit(const FeedCommentsChanged(_concertId + 1, 2, 5));
      await _settle();

      final posts = container.read(provider).posts!;
      expect(posts.firstWhere((post) => post.feedId == 2).commentCount, 2);
      expect(posts.firstWhere((post) => post.feedId == 3).commentCount, 0);
      expect(repository.reads, hasLength(reads));
    });
  });

  group('공지사항 전체', () {
    test('전체 공지를 최신순으로 읽고 끝에서 다음 페이지를 붙인다', () async {
      final repository = FakeFeedRepository([
        for (var id = 1; id <= 25; id++)
          feedPostSample(id, notice: true, visibility: FeedVisibility.team),
        feedPostSample(30),
      ]);
      final container = _container(repository);
      final provider = feedNoticeListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();

      expect(container.read(provider).notices, hasLength(20));
      expect(container.read(provider).notices!.first.feedId, 25);
      expect(repository.reads.first, 'notices ALL 1 20');

      await container.read(provider.notifier).loadMore();
      expect(container.read(provider).notices, hasLength(25));
      expect(container.read(provider).hasNext, isFalse);
    });
  });

  group('응답 전에 화면을 떠나면', () {
    test('삭제 응답이 늦게 와도 오류 없이 저장소에 남고, 다시 열면 반영돼 있다', () async {
      final repository = FakeFeedRepository([
        feedPostSample(1),
        feedPostSample(2),
      ])..gate = Completer();
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      final subscription = container.listen(provider, (_, _) {});
      await _settle();
      final notifier = container.read(provider.notifier);

      final delete = notifier.delete(container.read(provider).posts!.first);
      // 공연 페이지를 닫는다 (autoDispose).
      subscription.close();
      await _settle();
      expect(container.exists(provider), isFalse);

      repository.gate!.complete();
      await delete;

      container.listen(provider, (_, _) {});
      await _settle();
      expect(_ids(container.read(provider).posts), [1]);
    });

    test('하트 실패가 늦게 와도 오류 없이 버리고, 다시 열면 원래 값이다', () async {
      final repository = FakeFeedRepository([feedPostSample(2, reactions: 3)])
        ..gate = Completer()
        ..failure = const FeedFailure(FeedFailureReason.failed);
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      final subscription = container.listen(provider, (_, _) {});
      await _settle();

      final react = container
          .read(provider.notifier)
          .toggleReaction(container.read(provider).posts!.single);
      subscription.close();
      await _settle();
      repository.gate!.complete();
      await react;

      container.listen(provider, (_, _) {});
      await _settle();
      final post = container.read(provider).posts!.single;
      expect(post.reacted, isFalse);
      expect(post.reactionCount, 3);
      expect(container.read(provider).failure, isNull);
    });

    test('글쓰기 폼이 닫힌 뒤 성공해도 열린 피드 목록에는 글이 들어온다', () async {
      final repository = FakeFeedRepository([])..gate = Completer();
      final container = _container(repository);
      final list = feedListProvider(_concertId);
      container.listen(list, (_, _) {});
      await _settle();
      final form = feedPostCreateProvider(_concertId);
      final formSubscription = container.listen(form, (_, _) {});
      final viewModel = container.read(form.notifier)
        ..setTitle('리허설')
        ..setBody('3시');

      final submit = viewModel.submit();
      formSubscription.close();
      await _settle();
      expect(container.exists(form), isFalse);

      repository.gate!.complete();
      await submit;
      await _settle();

      expect(_ids(container.read(list).posts), [99]);
    });
  });

  group('글쓰기 폼', () {
    test('제목이나 본문이 없으면 보내지 않고 빈 칸을 알린다', () async {
      final repository = FakeFeedRepository([]);
      final container = _container(repository);
      final provider = feedPostCreateProvider(_concertId);
      container.listen(provider, (_, _) {});

      expect(container.read(provider).canSubmit, isFalse);
      await container.read(provider.notifier).submit();

      expect(repository.calls, isEmpty);
      expect(container.read(provider).issues, {
        FeedPostField.title: FeedPostIssue.missing,
        FeedPostField.body: FeedPostIssue.missing,
      });
      container.read(provider.notifier).setBody('3시');
      expect(container.read(provider).canSubmit, isFalse);
      container.read(provider.notifier).setTitle('리허설');
      expect(container.read(provider).canSubmit, isTrue);
    });

    test('우리 팀만을 고르면 내 밴드를 모두 고르고 저장한다', () async {
      final repository = FakeFeedRepository([]);
      final container = _container(repository);
      final provider = feedPostCreateProvider(_concertId);
      container.listen(provider, (_, _) {});
      final form = container.read(provider.notifier)
        ..setTitle('리허설')
        ..setBody('3시')
        ..setVisibility(FeedVisibility.team, _myBands);

      expect(container.read(provider).draft.bandIds, {7, 9});
      await form.submit();

      expect(repository.calls, ['create']);
      expect(repository.lastDraft!.bandIds, {7, 9});
      expect(container.read(provider).saved, isTrue);
      expect(container.read(provider).locked, isTrue);
    });

    test('보내는 중에는 다시 보내지 않는다', () async {
      final repository = FakeFeedRepository([])..gate = Completer();
      final container = _container(repository);
      final provider = feedPostCreateProvider(_concertId);
      container.listen(provider, (_, _) {});
      final form = container.read(provider.notifier)
        ..setTitle('리허설')
        ..setBody('3시');

      final first = form.submit();
      await form.submit();
      form.setTitle('바뀌지 않음');
      repository.gate!.complete();
      await first;

      expect(repository.calls, ['create']);
      expect(repository.lastDraft!.title, '리허설');
    });

    test('서버가 받지 않으면(금지어 등) 입력값을 남기고 서버 문구를 칸에 붙인다', () async {
      final repository = FakeFeedRepository([])
        ..failure = const FeedFailure(
          FeedFailureReason.invalid,
          serverReasons: {FeedPostField.body: '사용할 수 없는 단어가 포함돼 있어요'},
        );
      final container = _container(repository);
      final provider = feedPostCreateProvider(_concertId);
      container.listen(provider, (_, _) {});
      final form = container.read(provider.notifier)
        ..setTitle('리허설')
        ..setBody('3시');

      await form.submit();

      var state = container.read(provider);
      expect(state.draft.body, '3시');
      expect(state.failure, FeedFailureReason.invalid);
      expect(state.issues, {FeedPostField.body: FeedPostIssue.rejected});
      form.dismissFailure();
      state = container.read(provider);
      expect(state.failure, isNull);
      // 안내를 닫아도 칸 아래 문구는 고칠 때까지 남는다.
      expect(state.serverReasons[FeedPostField.body], '사용할 수 없는 단어가 포함돼 있어요');
      form.setBody('3시 반');
      expect(container.read(provider).serverReasons, isEmpty);
    });

    test('링크는 빈 값·중복을 빼고 최대 개수까지 붙인다', () {
      final container = _container(FakeFeedRepository([]));
      final provider = feedPostCreateProvider(_concertId);
      container.listen(provider, (_, _) {});
      final form = container.read(provider.notifier)
        ..addLink('  ')
        ..addLink('https://a.b')
        ..addLink(' https://a.b ');
      for (var i = 0; i < FeedPostDraft.linkMaxCount; i++) {
        form.addLink('https://x$i');
      }
      final links = container.read(provider).draft.linkUrls;
      expect(links, hasLength(FeedPostDraft.linkMaxCount));
      expect(links.first, 'https://a.b');
      form.removeLink(0);
      expect(container.read(provider).draft.linkUrls.first, 'https://x0');
    });

    test('수정은 상세 값으로 시작하고, 뺀 사진·파일만 빼고 그대로 보낸다', () async {
      final repository = FakeFeedRepository([
        feedPostSample(
          2,
          images: const [
            FeedImage(fileKey: 'k1', url: 'https://img/1'),
            FeedImage(fileKey: 'k2', url: 'https://img/2'),
          ],
          attachments: const [
            FeedAttachment(fileKey: 'f1', fileName: '셋리스트.pdf'),
          ],
        ),
      ]);
      final container = _container(repository);
      const ids = (_concertId, 2);
      await container.read(feedPostEditableProvider(ids).future);
      final provider = feedPostEditProvider(ids);
      container.listen(provider, (_, _) {});

      expect(container.read(provider).draft.title, '제목 2');
      final form = container.read(provider.notifier)
        ..setTitle('새 제목')
        ..removePhoto(0)
        ..removeAttachment(0);
      await form.submit();

      expect(repository.calls.last, 'update 2');
      expect(repository.lastDraft!.title, '새 제목');
      expect(
        [for (final image in repository.lastDraft!.images) image.fileKey],
        ['k2'],
      );
      expect(repository.lastDraft!.attachments, isEmpty);
    });
  });

  group('글 사진', () {
    late FakeFeedRepository repository;
    late FakePhotoPicker picker;
    late FakePhotoUploads uploads;
    final create = feedPostCreateProvider(_concertId);

    setUp(() {
      repository = FakeFeedRepository([]);
      picker = FakePhotoPicker();
      uploads = FakePhotoUploads();
    });

    Future<PhotoPickProblem?> add(
      FeedPostFormViewModel form,
      PickedPhoto photo,
    ) {
      picker.next = (_) async => photo;
      return form.addPhoto(PhotoSource.album);
    }

    (ProviderContainer, FeedPostFormViewModel) open() {
      final container = _container(
        repository,
        picker: picker,
        uploads: uploads,
      );
      container.listen(create, (_, _) {});
      return (
        container,
        container.read(create.notifier)
          ..setTitle('리허설')
          ..setBody('3시'),
      );
    }

    List<String> sentKeys() => [
      for (final image in repository.lastDraft!.images) image.fileKey,
    ];

    test('수정할 때 남긴 사진 뒤에 새 사진을 올려 받은 키를 순서대로 보낸다', () async {
      repository = FakeFeedRepository([
        feedPostSample(
          2,
          images: const [
            FeedImage(fileKey: 'k1', url: 'https://img/1'),
            FeedImage(fileKey: 'k2', url: 'https://img/2'),
          ],
        ),
      ]);
      final container = _container(
        repository,
        picker: picker,
        uploads: uploads,
      );
      const ids = (_concertId, 2);
      await container.read(feedPostEditableProvider(ids).future);
      final provider = feedPostEditProvider(ids);
      container.listen(provider, (_, _) {});
      final form = container.read(provider.notifier);
      for (final name in ['a', 'b', 'c']) {
        await add(form, pickedPhotoSample(name));
      }
      // 화면 순서는 k1, k2, a, b, c다. b와 k1을 뺀다.
      form
        ..removePhoto(3)
        ..removePhoto(0);
      expect(uploads.uploaded, isEmpty, reason: '올리기 전에는 업로드하지 않는다');

      await form.submit();

      expect(uploads.uploaded, [
        (UploadPurpose.feedImage, '/qa/a.jpg', 2048, 'image/jpeg'),
        (UploadPurpose.feedImage, '/qa/c.jpg', 2048, 'image/jpeg'),
      ]);
      expect(sentKeys(), [
        'k2',
        FakePhotoUploads.keyOf('/qa/a.jpg'),
        FakePhotoUploads.keyOf('/qa/c.jpg'),
      ]);
      expect(container.read(provider).saved, isTrue);
    });

    test('중간에 업로드가 실패하면 글을 보내지 않고, 다시 누르면 남은 사진만 올린다', () async {
      final (container, form) = open();
      await add(form, pickedPhotoSample('a'));
      await add(form, pickedPhotoSample('b'));
      uploads.onUpload = (path) async {
        if (path == '/qa/b.jpg') {
          throw const UploadFailure(UploadFailureReason.network);
        }
      };

      await form.submit();

      expect(repository.calls, isEmpty);
      var state = container.read(create);
      expect(state.failure, FeedFailureReason.photoUploadFailed);
      expect(state.photoCount, 2);
      expect(state.draft.body, '3시');

      form.dismissFailure();
      state = container.read(create);
      expect((state.failure, state.photoCount), (null, 2));
      uploads
        ..uploaded.clear()
        ..onUpload = (_) async {};
      await form.submit();

      expect([for (final file in uploads.uploaded) file.$2], ['/qa/b.jpg']);
      expect(sentKeys(), [
        FakePhotoUploads.keyOf('/qa/a.jpg'),
        FakePhotoUploads.keyOf('/qa/b.jpg'),
      ]);
    });

    test('서버가 사진을 받지 않으면 다른 이유로 알리고 사진을 뺄 수 있다', () async {
      final (container, form) = open();
      await add(form, pickedPhotoSample('a'));
      uploads.onUpload = (_) async =>
          throw const UploadFailure(UploadFailureReason.rejected);

      await form.submit();

      expect(container.read(create).failure, FeedFailureReason.photoRejected);
      form.removePhoto(0);
      await form.submit();
      expect(repository.calls, ['create']);
      expect(sentKeys(), isEmpty);
    });

    test('글 저장만 실패하면 다시 눌러도 사진을 또 올리지 않는다', () async {
      final (_, form) = open();
      await add(form, pickedPhotoSample('a'));
      repository.failure = const FeedFailure(FeedFailureReason.failed);
      await form.submit();
      repository.failure = null;
      await form.submit();

      expect(uploads.uploaded, hasLength(1));
      expect(sentKeys(), [FakePhotoUploads.keyOf('/qa/a.jpg')]);
    });

    test('사진을 올리는 중에 화면을 닫으면 글을 보내지 않는다', () async {
      final container = _container(
        repository,
        picker: picker,
        uploads: uploads,
      );
      final subscription = container.listen(create, (_, _) {});
      final form = container.read(create.notifier)
        ..setTitle('리허설')
        ..setBody('3시');
      await add(form, pickedPhotoSample('a'));
      final gate = Completer<void>();
      uploads.onUpload = (_) => gate.future;

      final submit = form.submit();
      subscription.close();
      await _settle();
      expect(container.exists(create), isFalse);
      gate.complete();
      await submit;

      expect(repository.calls, isEmpty);
    });

    test('붙일 수 없는 사진은 이유를 알리고 붙이지 않는다', () async {
      final (container, form) = open();
      expect(
        await add(
          form,
          pickedPhotoSample('big', sizeBytes: FeedPostDraft.photoMaxBytes + 1),
        ),
        PhotoPickProblem.tooLarge,
      );
      expect(
        await add(form, pickedPhotoSample('gif', contentType: null)),
        PhotoPickProblem.unsupportedType,
      );
      for (final (source, problem) in [
        (PhotoSource.album, PhotoPickProblem.albumDenied),
        (PhotoSource.camera, PhotoPickProblem.cameraDenied),
      ]) {
        picker.next = (source) async => throw PhotoAccessDenied(source);
        expect(await form.addPhoto(source), problem);
      }
      picker.next = (_) async => null;
      expect(await form.addPhoto(PhotoSource.album), isNull);
      expect(container.read(create).photoCount, 0);

      expect(
        await add(
          form,
          pickedPhotoSample('max', sizeBytes: FeedPostDraft.photoMaxBytes),
        ),
        isNull,
      );
      expect(container.read(create).photoCount, 1);
    });

    test('최대 장수를 채우면 더 고르지 않는다', () async {
      final (container, form) = open();
      for (var i = 0; i < FeedPostDraft.photoMaxCount; i++) {
        await add(form, pickedPhotoSample('$i'));
      }
      expect(container.read(create).canAddPhoto, isFalse);
      picker.sources.clear();
      await add(form, pickedPhotoSample('over'));
      expect(picker.sources, isEmpty);
      expect(container.read(create).photoCount, FeedPostDraft.photoMaxCount);
    });
  });
}
