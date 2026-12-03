import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/sdk/photo_picker.dart';
import 'package:highfive/features/feeds/models/feed_failure.dart';
import 'package:highfive/features/feeds/models/feed_post.dart';
import 'package:highfive/features/feeds/models/feed_post_draft.dart';
import 'package:highfive/features/feeds/presentation/providers/feed_providers.dart';
import 'package:highfive/features/feeds/presentation/view_models/feed_list_view_model.dart';
import 'package:highfive/features/feeds/presentation/view_models/feed_post_form_view_model.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../helpers/fake_feed_repository.dart';

const _concertId = feedSampleConcertId;
const _myBands = [
  FeedBand(bandId: 7, name: '오프비트'),
  FeedBand(bandId: 9, name: '소음공장'),
];

class _FakePicker extends PhotoPicker {
  _FakePicker() : super(ImagePicker());

  Object? next = const PickedPhoto(
    path: '/tmp/a.jpg',
    sizeBytes: 1,
    contentType: 'image/jpeg',
  );

  @override
  Future<PickedPhoto?> pick(PhotoSource source) async => switch (next) {
    final PickedPhoto photo => photo,
    final Exception error => throw error,
    _ => null,
  };
}

ProviderContainer _container(
  FakeFeedRepository repository, [
  PhotoPicker? picker,
]) {
  final container = ProviderContainer(
    overrides: [
      feedRepositoryProvider.overrideWithValue(repository),
      feedPhotoPickerProvider.overrideWithValue(picker ?? _FakePicker()),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('피드 목록', () {
    test('공지는 위 공지사항에만, 나머지는 피드로 나누고 칩으로 거른다', () async {
      final repository = FakeFeedRepository([
        feedPostSample(1, notice: true),
        feedPostSample(2),
        feedPostSample(3, visibility: FeedVisibility.team),
      ]);
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();

      var state = container.read(provider);
      expect(state.notices.map((post) => post.feedId), [1]);
      expect(state.feed.map((post) => post.feedId), [2, 3]);

      container.read(provider.notifier).selectScope(FeedScope.team);
      state = container.read(provider);
      expect(state.notices, isEmpty);
      expect(state.feed.map((post) => post.feedId), [3]);
    });

    test('최신순·오래된순으로 카드를 정렬한다', () async {
      final repository = FakeFeedRepository([
        feedPostSample(1, createdAt: DateTime(2026, 12, 2)),
        feedPostSample(2, createdAt: DateTime(2026, 12, 3)),
        feedPostSample(3, createdAt: DateTime(2026, 12, 1)),
      ]);
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();

      expect(container.read(provider).feed.map((post) => post.feedId), [
        2,
        1,
        3,
      ]);
      container.read(provider.notifier).selectSort(FeedSort.oldest);
      expect(container.read(provider).feed.map((post) => post.feedId), [
        3,
        1,
        2,
      ]);
    });

    test('하트는 바로 바뀌어 보이고 응답 수로 맞춘다. 요청 중엔 다시 보내지 않는다', () async {
      final repository = FakeFeedRepository([feedPostSample(2, reactions: 3)])
        ..gate = Completer();
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();
      final notifier = container.read(provider.notifier);

      final post = container.read(provider).feed.single;
      final first = notifier.toggleReaction(post);
      expect(container.read(provider).feed.single.reacted, isTrue);
      expect(container.read(provider).feed.single.reactionCount, 4);
      await notifier.toggleReaction(container.read(provider).feed.single);
      repository.gate!.complete();
      await first;

      expect(repository.calls, ['reaction 2 true']);
      expect(container.read(provider).feed.single.reactionCount, 10);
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
          .toggleReaction(container.read(provider).feed.single);

      final state = container.read(provider);
      expect(state.feed.single.reacted, isFalse);
      expect(state.feed.single.reactionCount, 3);
      expect(state.failure, FeedFailureReason.forbidden);
      container.read(provider.notifier).acknowledge();
      expect(container.read(provider).failure, isNull);
    });

    test('공지로 올리고 삭제하면 저장소 변경을 듣고 다시 읽는다', () async {
      final repository = FakeFeedRepository([feedPostSample(2)]);
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      container.listen(provider, (_, _) {});
      await _settle();
      final notifier = container.read(provider.notifier);

      await notifier.setNotice(
        container.read(provider).feed.single,
        notice: true,
      );
      await _settle();
      expect(container.read(provider).notices.single.feedId, 2);

      await notifier.delete(container.read(provider).notices.single);
      await _settle();
      expect(container.read(provider).posts, isEmpty);
      expect(repository.calls, ['update 2', 'delete 2']);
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
          .delete(container.read(provider).feed.single);

      expect(container.read(provider).posts, isEmpty);
      expect(container.read(provider).failure, FeedFailureReason.postMissing);
    });
  });

  group('응답 전에 화면을 떠나면', () {
    test('삭제·공지 응답이 늦게 와도 오류 없이 저장소에 남고, 다시 열면 반영돼 있다', () async {
      final repository = FakeFeedRepository([
        feedPostSample(1),
        feedPostSample(2),
      ])..gate = Completer();
      final container = _container(repository);
      final provider = feedListProvider(_concertId);
      final subscription = container.listen(provider, (_, _) {});
      await _settle();
      final notifier = container.read(provider.notifier);

      final delete = notifier.delete(container.read(provider).feed.first);
      // 공연 페이지를 닫는다 (autoDispose).
      subscription.close();
      await _settle();
      expect(container.exists(provider), isFalse);

      repository.gate!.complete();
      await delete;

      container.listen(provider, (_, _) {});
      await _settle();
      expect(container.read(provider).feed.map((post) => post.feedId), [2]);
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
          .toggleReaction(container.read(provider).feed.single);
      subscription.close();
      await _settle();
      repository.gate!.complete();
      await react;

      container.listen(provider, (_, _) {});
      await _settle();
      final post = container.read(provider).feed.single;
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
      final viewModel = container.read(form.notifier)..setBody('3시');

      final submit = viewModel.submit(const []);
      formSubscription.close();
      await _settle();
      expect(container.exists(form), isFalse);

      repository.gate!.complete();
      await submit;
      await _settle();

      expect(container.read(list).feed.single.feedId, 99);
    });
  });

  group('글쓰기 폼', () {
    test('본문이 없으면 보내지 않고 알린다 (제목은 선택)', () async {
      final repository = FakeFeedRepository([]);
      final container = _container(repository);
      final provider = feedPostCreateProvider(_concertId);
      container.listen(provider, (_, _) {});

      expect(container.read(provider).canSubmit, isFalse);
      await container.read(provider.notifier).submit(_myBands);

      expect(repository.calls, isEmpty);
      expect(container.read(provider).issues.keys, [FeedPostField.body]);
    });

    test('우리 팀만을 고르면 내 밴드를 모두 고르고, 그 밴드 이름으로 저장한다', () async {
      final repository = FakeFeedRepository([]);
      final container = _container(repository);
      final provider = feedPostCreateProvider(_concertId);
      container.listen(provider, (_, _) {});
      final form = container.read(provider.notifier)
        ..setTitle('리허설')
        ..setBody('3시')
        ..setVisibility(FeedVisibility.team, _myBands);

      expect(container.read(provider).draft.bandIds, {7, 9});
      await form.submit(_myBands);

      expect(repository.calls, ['create']);
      expect(repository.lastBands, _myBands);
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

      final first = form.submit(_myBands);
      await form.submit(_myBands);
      form.setTitle('바뀌지 않음');
      repository.gate!.complete();
      await first;

      expect(repository.calls, ['create']);
      expect(repository.lastDraft!.title, '리허설');
    });

    test('실패하면 입력값을 남기고 서버 문구를 칸에 붙인다', () async {
      final repository = FakeFeedRepository([])
        ..failure = const FeedFailure(
          FeedFailureReason.invalid,
          serverReasons: {FeedPostField.title: '100자 이하'},
        );
      final container = _container(repository);
      final provider = feedPostCreateProvider(_concertId);
      container.listen(provider, (_, _) {});
      final form = container.read(provider.notifier)
        ..setTitle('리허설')
        ..setBody('3시');

      await form.submit(_myBands);

      final state = container.read(provider);
      expect(state.draft.title, '리허설');
      expect(state.failure, FeedFailureReason.invalid);
      expect(state.issues, {FeedPostField.title: FeedPostIssue.rejected});
      expect(state.serverReasons[FeedPostField.title], '100자 이하');
      form.dismissFailure();
      expect(container.read(provider).failure, isNull);
    });

    test('사진은 최대 장수까지 붙이고, 접근 거부를 알린다', () async {
      final picker = _FakePicker();
      final container = _container(FakeFeedRepository([]), picker);
      final provider = feedPostCreateProvider(_concertId);
      container.listen(provider, (_, _) {});
      final form = container.read(provider.notifier);

      for (var i = 0; i < FeedPostDraft.photoMaxCount + 2; i++) {
        await form.addPhoto(PhotoSource.album);
      }
      expect(
        container.read(provider).draft.photoPaths,
        hasLength(FeedPostDraft.photoMaxCount),
      );
      form.removePhoto(0);

      picker.next = const PhotoAccessDenied(PhotoSource.camera);
      await form.addPhoto(PhotoSource.camera);
      expect(container.read(provider).photoDenied, PhotoSource.camera);
      form.acknowledgePhotoDenied();
      expect(container.read(provider).photoDenied, isNull);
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

    test('수정은 글 값으로 시작하고 그 글을 바꾼다', () async {
      final repository = FakeFeedRepository([feedPostSample(2)]);
      final container = _container(repository);
      const ids = (_concertId, 2);
      await container.read(feedPostEditableProvider(ids).future);
      final provider = feedPostEditProvider(ids);
      container.listen(provider, (_, _) {});

      expect(container.read(provider).draft.title, '제목 2');
      final form = container.read(provider.notifier)..setTitle('새 제목');
      await form.submit(_myBands);

      expect(repository.calls, ['update 2']);
      expect(repository.lastDraft!.title, '새 제목');
    });
  });
}
