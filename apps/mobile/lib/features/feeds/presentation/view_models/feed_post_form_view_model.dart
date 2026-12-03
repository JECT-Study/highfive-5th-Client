import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/sdk/photo_picker.dart';
import '../../models/feed_failure.dart';
import '../../models/feed_post.dart';
import '../../models/feed_post_draft.dart';
import '../providers/feed_providers.dart';

/// 글쓰기·수정 폼 상태. 입력값([draft])도 여기 둔다. 실패해도 지우지 않아 그대로 다시 보낼 수 있다.
class FeedPostFormState {
  const FeedPostFormState({
    this.draft = const FeedPostDraft(),
    this.issues = const {},
    this.serverReasons = const {},
    this.submitting = false,
    this.failure,
    this.saved = false,
    this.photoDenied,
  });

  final FeedPostDraft draft;

  /// 고쳐야 할 항목. 올리기를 누른 뒤에만 채운다.
  final Map<FeedPostField, FeedPostIssue> issues;

  /// `COMMON_004`의 서버 문구.
  final Map<FeedPostField, String> serverReasons;

  /// 보내는 중. 올리기는 다시 눌리지 않는다.
  final bool submitting;

  /// 마지막 요청이 실패한 이유. 화면은 이 값이 생기면 안내를 띄운다.
  final FeedFailureReason? failure;

  /// 저장했다. 화면이 닫힌다.
  final bool saved;

  /// 사진 접근을 거부했다. 화면이 설정 안내를 띄운다.
  final PhotoSource? photoDenied;

  /// 다시 보낼 수 없다: 보내는 중이거나 이미 저장했다.
  bool get locked => submitting || saved;

  /// 올리기 버튼을 켠다: 제목·본문이 있고 보내는 중이 아니다.
  bool get canSubmit =>
      !locked && draft.title.trim().isNotEmpty && draft.body.trim().isNotEmpty;

  FeedPostFormState _editing(FeedPostDraft draft, [FeedPostField? field]) =>
      FeedPostFormState(
        draft: draft,
        // 고친 칸의 안내만 지운다.
        issues: {...issues}..remove(field),
        serverReasons: {...serverReasons}..remove(field),
      );
}

/// 글 폼의 입력·검증·보내기. 작성과 수정은 처음 값과 [send]만 다르다.
/// 화면을 닫으면(로그아웃 포함) 버리고, 그 뒤에 도착한 응답은 반영하지 않는다.
abstract class FeedPostFormViewModel extends Notifier<FeedPostFormState> {
  int get concertId;

  /// 검증을 통과한 [draft]를 서버에 보낸다.
  @protected
  Future<void> send(FeedPostDraft draft, List<FeedBand> bands);

  void setNotice(bool notice) {
    if (state.locked) return;
    state = state._editing(state.draft.copyWith(isNotice: notice));
  }

  /// 공개 대상을 고른다. 우리 팀만이면 내 밴드를 모두 고른다.
  /// 두 팀 중 하나만 고르는 화면은 Figma가 나오면 붙인다 (docs/api/concert-feed.md).
  void setVisibility(FeedVisibility visibility, List<FeedBand> myBands) {
    if (state.locked) return;
    state = state._editing(
      state.draft.copyWith(
        visibility: visibility,
        bandIds:
            visibility == FeedVisibility.team && state.draft.bandIds.isEmpty
            ? {for (final band in myBands) band.bandId}
            : null,
      ),
      FeedPostField.bands,
    );
  }

  void setTitle(String title) {
    if (state.locked) return;
    state = state._editing(
      state.draft.copyWith(title: title),
      FeedPostField.title,
    );
  }

  void setBody(String body) {
    if (state.locked) return;
    state = state._editing(
      state.draft.copyWith(body: body),
      FeedPostField.body,
    );
  }

  /// 사진을 하나 골라 뒤에 붙인다. 최대 장수면 묻지 않는다.
  Future<void> addPhoto(PhotoSource source) async {
    if (state.locked ||
        state.draft.photoPaths.length >= FeedPostDraft.photoMaxCount) {
      return;
    }
    final operation = ref;
    try {
      final photo = await ref.read(feedPhotoPickerProvider).pick(source);
      if (!operation.mounted || photo == null || state.locked) return;
      if (state.draft.photoPaths.length >= FeedPostDraft.photoMaxCount) return;
      state = state._editing(
        state.draft.copyWith(
          photoPaths: [...state.draft.photoPaths, photo.path],
        ),
        FeedPostField.photos,
      );
    } on PhotoAccessDenied catch (denied) {
      if (!operation.mounted) return;
      state = FeedPostFormState(
        draft: state.draft,
        issues: state.issues,
        serverReasons: state.serverReasons,
        photoDenied: denied.source,
      );
    } catch (error) {
      if (kDebugMode) debugPrint('[FeedPostForm] 사진 고르기 실패: $error');
    }
  }

  void removePhoto(int index) {
    if (state.locked) return;
    final photos = [...state.draft.photoPaths]..removeAt(index);
    state = state._editing(
      state.draft.copyWith(photoPaths: photos),
      FeedPostField.photos,
    );
  }

  /// 링크를 붙인다. 빈 값·중복·최대 개수면 무시한다.
  void addLink(String url) {
    final link = url.trim();
    if (state.locked ||
        link.isEmpty ||
        state.draft.linkUrls.contains(link) ||
        state.draft.linkUrls.length >= FeedPostDraft.linkMaxCount) {
      return;
    }
    state = state._editing(
      state.draft.copyWith(linkUrls: [...state.draft.linkUrls, link]),
      FeedPostField.links,
    );
  }

  void removeLink(int index) {
    if (state.locked) return;
    final links = [...state.draft.linkUrls]..removeAt(index);
    state = state._editing(
      state.draft.copyWith(linkUrls: links),
      FeedPostField.links,
    );
  }

  /// 사진 접근 거부 안내를 닫았다.
  void acknowledgePhotoDenied() {
    if (state.photoDenied == null) return;
    state = state._editing(state.draft);
  }

  /// 입력값을 검사하고, 통과하면 보낸다. [myBands]는 이 공연에 참여한 내 밴드다.
  Future<void> submit(List<FeedBand> myBands) async {
    if (state.locked) return;
    final draft = state.draft;
    final issues = draft.validate();
    if (issues.isNotEmpty) {
      state = FeedPostFormState(draft: draft, issues: issues);
      return;
    }
    final bands = switch (draft.visibility) {
      FeedVisibility.all => myBands,
      FeedVisibility.team => [
        for (final band in myBands)
          if (draft.bandIds.contains(band.bandId)) band,
      ],
    };
    state = FeedPostFormState(draft: draft, submitting: true);
    final operation = ref;
    try {
      await send(draft, bands);
      if (!operation.mounted) return;
      state = FeedPostFormState(draft: draft, saved: true);
    } on FeedFailure catch (failure) {
      if (!operation.mounted) return;
      if (kDebugMode) debugPrint('[FeedPostForm] 저장 실패: $failure');
      state = FeedPostFormState(
        draft: draft,
        issues: {
          for (final field in failure.serverReasons.keys)
            field: FeedPostIssue.rejected,
        },
        serverReasons: failure.serverReasons,
        failure: failure.reason,
      );
    } catch (error) {
      if (!operation.mounted) return;
      if (kDebugMode) debugPrint('[FeedPostForm] 저장 실패: $error');
      state = FeedPostFormState(
        draft: draft,
        failure: FeedFailureReason.failed,
      );
    }
  }

  /// 실패 안내를 닫았다.
  void dismissFailure() {
    if (state.failure == null) return;
    state = FeedPostFormState(
      draft: state.draft,
      issues: state.issues,
      serverReasons: state.serverReasons,
    );
  }
}

/// 공연 ID별 글쓰기.
///
/// 응답을 받지 못한 채 다시 보내면 글이 두 개 생길 수 있다 (서버에 중복 방지 키가 없다).
/// 그래서 보내는 중에는 다시 누를 수 없고, 실패 안내에서도 피드를 확인하라고 알린다.
final feedPostCreateProvider = NotifierProvider.autoDispose
    .family<FeedPostCreateViewModel, FeedPostFormState, int>(
      FeedPostCreateViewModel.new,
      dependencies: [feedRepositoryProvider, feedPhotoPickerProvider],
    );

class FeedPostCreateViewModel extends FeedPostFormViewModel {
  FeedPostCreateViewModel(this.concertId);

  @override
  final int concertId;

  @override
  FeedPostFormState build() => const FeedPostFormState();

  @override
  Future<void> send(FeedPostDraft draft, List<FeedBand> bands) =>
      ref.read(feedRepositoryProvider).create(concertId, draft, bands: bands);
}

/// 수정할 글. 화면은 글을 찾은 뒤에만 [feedPostEditProvider]를 쓴다.
final feedPostEditableProvider = FutureProvider.autoDispose
    .family<FeedPost?, (int, int)>((ref, ids) async {
      final (concertId, feedId) = ids;
      final posts = await ref
          .watch(feedRepositoryProvider)
          .fetchFeed(concertId);
      return posts.where((post) => post.feedId == feedId).firstOrNull;
    }, dependencies: [feedRepositoryProvider]);

/// (공연 ID, 글 ID)별 수정. 같은 내용으로 다시 보내도 결과가 같다 (PUT).
final feedPostEditProvider = NotifierProvider.autoDispose
    .family<FeedPostEditViewModel, FeedPostFormState, (int, int)>(
      FeedPostEditViewModel.new,
      dependencies: [
        feedRepositoryProvider,
        feedPhotoPickerProvider,
        feedPostEditableProvider,
      ],
    );

class FeedPostEditViewModel extends FeedPostFormViewModel {
  FeedPostEditViewModel(this.ids);

  final (int, int) ids;

  @override
  int get concertId => ids.$1;

  FeedPost get _post => ref.read(feedPostEditableProvider(ids)).requireValue!;

  @override
  FeedPostFormState build() => FeedPostFormState(draft: _post.toDraft());

  @override
  Future<void> send(FeedPostDraft draft, List<FeedBand> bands) =>
      ref.read(feedRepositoryProvider).update(_post, draft, bands: bands);
}
