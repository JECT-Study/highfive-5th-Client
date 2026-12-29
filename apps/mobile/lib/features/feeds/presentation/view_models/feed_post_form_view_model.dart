import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/sdk/photo_pick_problem.dart';
import '../../../../core/sdk/photo_picker.dart';
import '../../../uploads/models/upload_failure.dart';
import '../../../uploads/models/upload_purpose.dart';
import '../../models/feed_failure.dart';
import '../../models/feed_post.dart';
import '../../models/feed_post_draft.dart';
import '../providers/feed_providers.dart';

/// 글쓰기·수정 폼 상태. 입력값([draft])도 여기 둔다. 실패해도 지우지 않아 그대로 다시 보낼 수 있다.
class FeedPostFormState {
  const FeedPostFormState({
    this.draft = const FeedPostDraft(),
    this.newPhotos = const [],
    this.issues = const {},
    this.serverReasons = const {},
    this.submitting = false,
    this.failure,
    this.saved = false,
  });

  final FeedPostDraft draft;

  /// 새로 골라 아직 올리지 않은 사진. 화면과 글에서 [FeedPostDraft.images] 뒤에 온다.
  final List<PickedPhoto> newPhotos;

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

  /// 다시 보낼 수 없다: 보내는 중이거나 이미 저장했다.
  bool get locked => submitting || saved;

  /// 올리기 버튼을 켠다: 제목과 본문이 있고 보내는 중이 아니다.
  bool get canSubmit =>
      !locked && draft.title.trim().isNotEmpty && draft.body.trim().isNotEmpty;

  int get photoCount => draft.images.length + newPhotos.length;

  bool get canAddPhoto => !locked && photoCount < FeedPostDraft.photoMaxCount;

  FeedPostFormState _editing(
    FeedPostDraft draft, [
    FeedPostField? field,
    List<PickedPhoto>? newPhotos,
  ]) => FeedPostFormState(
    draft: draft,
    newPhotos: newPhotos ?? this.newPhotos,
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
  Future<void> send(FeedPostDraft draft);

  void setNotice(bool notice) {
    if (state.locked) return;
    state = state._editing(state.draft.copyWith(isNotice: notice));
  }

  /// 공개 대상을 고른다. 우리 팀만이면 처음에는 내 밴드를 모두 고른다.
  /// 두 팀 이상이면 [toggleBand]로 보일 팀을 고른다.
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

  /// 우리 팀만에서 보일 팀을 켜고 끈다 (Figma 3479:114845). 모두 끄면 올리기 전에 팀을 고르라고 안내한다.
  void toggleBand(int bandId) {
    if (state.locked) return;
    final bandIds = {...state.draft.bandIds};
    if (!bandIds.remove(bandId)) bandIds.add(bandId);
    state = state._editing(
      state.draft.copyWith(bandIds: bandIds),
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

  /// 앨범·카메라에서 한 장을 골라 맨 뒤에 붙인다. 올리기를 누를 때 업로드한다.
  /// 고르지 못했으면 그 이유를 돌려준다. 취소했거나 붙였으면 null이다.
  Future<PhotoPickProblem?> addPhoto(PhotoSource source) async {
    if (!state.canAddPhoto) return null;
    final operation = ref;
    final PickedPhoto? photo;
    try {
      photo = await ref.read(feedPhotoPickerProvider).pick(source);
    } on PhotoAccessDenied catch (error) {
      return error.source == PhotoSource.camera
          ? PhotoPickProblem.cameraDenied
          : PhotoPickProblem.albumDenied;
    } on Exception catch (error) {
      if (kDebugMode) debugPrint('[FeedPostForm] 사진 고르기 실패: $error');
      return PhotoPickProblem.unknown;
    }
    if (photo == null || !operation.mounted || !state.canAddPhoto) return null;
    if (photo.sizeBytes > FeedPostDraft.photoMaxBytes) {
      return PhotoPickProblem.tooLarge;
    }
    if (photo.contentType == null) return PhotoPickProblem.unsupportedType;
    state = state._editing(state.draft, FeedPostField.photos, [
      ...state.newPhotos,
      photo,
    ]);
    return null;
  }

  /// 화면에 보이는 순서([FeedPostDraft.images] 다음 새 사진)의 [index]번째 사진을 뺀다.
  void removePhoto(int index) {
    if (state.locked) return;
    final images = [...state.draft.images];
    final newPhotos = [...state.newPhotos];
    if (index < images.length) {
      images.removeAt(index);
    } else {
      newPhotos.removeAt(index - images.length);
    }
    state = state._editing(
      state.draft.copyWith(images: images),
      FeedPostField.photos,
      newPhotos,
    );
  }

  /// 이미 올린 파일을 뺀다.
  void removeAttachment(int index) {
    if (state.locked) return;
    final files = [...state.draft.attachments]..removeAt(index);
    state = state._editing(
      state.draft.copyWith(attachments: files),
      FeedPostField.files,
    );
  }

  /// "링크 추가": 빈 링크 줄을 하나 붙인다 (Figma 3479:118416). 최대 개수면 무시한다.
  void addLinkRow() {
    if (state.locked ||
        state.draft.linkUrls.length >= FeedPostDraft.linkMaxCount) {
      return;
    }
    state = state._editing(
      state.draft.copyWith(linkUrls: [...state.draft.linkUrls, '']),
      FeedPostField.links,
    );
  }

  /// 링크 줄 [index]의 주소를 바꾼다. 빈 줄은 올릴 때 빠진다.
  void changeLink(int index, String url) {
    if (state.locked || index >= state.draft.linkUrls.length) return;
    final links = [...state.draft.linkUrls]..[index] = url;
    state = state._editing(
      state.draft.copyWith(linkUrls: links),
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

  /// 입력값을 검사하고, 통과하면 새 사진을 올린 뒤 글을 보낸다.
  /// 사진을 하나라도 못 올리면 글을 보내지 않는다. 이미 올린 사진은 남겨 다시 눌러도 또 올리지 않는다.
  Future<void> submit() async {
    if (state.locked) return;
    var draft = state.draft;
    var newPhotos = state.newPhotos;
    final issues = draft.validate();
    if (issues.isNotEmpty) {
      state = FeedPostFormState(
        draft: draft,
        newPhotos: newPhotos,
        issues: issues,
      );
      return;
    }
    state = FeedPostFormState(
      draft: draft,
      newPhotos: newPhotos,
      submitting: true,
    );
    final operation = ref;
    void fail(
      FeedFailureReason reason,
      Object error, [
      Map<FeedPostField, String> serverReasons = const {},
    ]) {
      if (!operation.mounted) return;
      if (kDebugMode) debugPrint('[FeedPostForm] 저장 실패: $error');
      state = FeedPostFormState(
        draft: draft,
        newPhotos: newPhotos,
        issues: {
          for (final field in serverReasons.keys) field: FeedPostIssue.rejected,
        },
        serverReasons: serverReasons,
        failure: reason,
      );
    }

    try {
      while (newPhotos.isNotEmpty) {
        final photo = newPhotos.first;
        final file = await ref
            .read(feedUploadRepositoryProvider)
            .upload(
              purpose: UploadPurpose.feedImage,
              path: photo.path,
              sizeBytes: photo.sizeBytes,
              // addPhoto가 형식을 아는 사진만 담는다.
              contentType: photo.contentType!,
            );
        // 올리는 동안 화면을 닫았으면 글을 보내지 않는다.
        if (!operation.mounted) return;
        draft = draft.copyWith(
          images: [
            ...draft.images,
            FeedImage(fileKey: file.fileKey, url: file.fileUrl),
          ],
        );
        newPhotos = newPhotos.sublist(1);
      }
      await send(draft);
      if (!operation.mounted) return;
      state = FeedPostFormState(draft: draft, saved: true);
    } on FeedFailure catch (failure) {
      fail(failure.reason, failure, failure.serverReasons);
    } on UploadFailure catch (failure) {
      fail(
        failure.reason == UploadFailureReason.rejected
            ? FeedFailureReason.photoRejected
            : FeedFailureReason.photoUploadFailed,
        failure,
      );
    } catch (error) {
      fail(FeedFailureReason.failed, error);
    }
  }

  /// 실패 안내를 닫았다.
  void dismissFailure() {
    if (state.failure == null) return;
    state = FeedPostFormState(
      draft: state.draft,
      newPhotos: state.newPhotos,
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
      dependencies: [
        feedRepositoryProvider,
        feedPhotoPickerProvider,
        feedUploadRepositoryProvider,
      ],
    );

class FeedPostCreateViewModel extends FeedPostFormViewModel {
  FeedPostCreateViewModel(this.concertId);

  @override
  final int concertId;

  @override
  FeedPostFormState build() => const FeedPostFormState();

  @override
  Future<void> send(FeedPostDraft draft) =>
      ref.read(feedRepositoryProvider).create(concertId, draft);
}

/// 수정할 글 (상세: 본문 전체와 사진·파일·링크). 화면은 글을 읽은 뒤에만 [feedPostEditProvider]를 쓴다.
/// 없거나 볼 수 없으면 [FeedFailure]로 실패한다.
final feedPostEditableProvider = FutureProvider.autoDispose
    .family<FeedPost, (int, int)>(
      (ref, ids) => ref.watch(feedRepositoryProvider).fetchPost(ids.$1, ids.$2),
      dependencies: [feedRepositoryProvider],
      retry: (_, _) => null,
    );

/// (공연 ID, 글 ID)별 수정. 같은 내용으로 다시 보내도 결과가 같다 (PUT).
final feedPostEditProvider = NotifierProvider.autoDispose
    .family<FeedPostEditViewModel, FeedPostFormState, (int, int)>(
      FeedPostEditViewModel.new,
      dependencies: [
        feedRepositoryProvider,
        feedPostEditableProvider,
        feedPhotoPickerProvider,
        feedUploadRepositoryProvider,
      ],
    );

class FeedPostEditViewModel extends FeedPostFormViewModel {
  FeedPostEditViewModel(this.ids);

  final (int, int) ids;

  @override
  int get concertId => ids.$1;

  FeedPost get _post => ref.read(feedPostEditableProvider(ids)).requireValue;

  @override
  FeedPostFormState build() => FeedPostFormState(draft: _post.toDraft());

  @override
  Future<void> send(FeedPostDraft draft) =>
      ref.read(feedRepositoryProvider).update(_post, draft);
}
