import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../../core/sdk/photo_picker.dart';
import '../../../auth/models/photo_pick_problem.dart';
import '../../../uploads/models/upload_failure.dart';
import '../../../uploads/models/upload_purpose.dart';
import '../../models/band_draft.dart';
import '../../models/band_failure.dart';
import '../../models/band_options.dart';
import '../../models/band_profile_form.dart';
import '../../models/band_rules.dart';
import '../providers/band_profile_providers.dart';
import '../providers/band_providers.dart';

part 'band_edit_view_model.freezed.dart';

/// 밴드 [bandId] 프로필 수정 화면(기능명세서 50, Figma 1372:21851)의 상태와 명령. 화면을 닫으면 정리된다.
final bandEditViewModelProvider = NotifierProvider.autoDispose
    .family<BandEditViewModel, BandEditState, int>(BandEditViewModel.new);

enum BandEditStatus {
  /// 현재 값을 읽는 중.
  loading,

  /// 고칠 수 있다.
  ready,

  /// 없는 밴드이거나 팀원이 아니다 (읽을 때 또는 저장할 때 서버가 알려 준다). 화면은 안내 후 닫는다.
  notEditable,

  /// 현재 값을 읽지 못했다. 화면은 "다시 시도"를 보인다.
  loadFailed,
}

/// `사진 및 영상` 칸 하나: 이미 올린 사진이거나, 방금 고른 기기 안 사진(저장할 때 올린다).
@freezed
sealed class BandEditPhoto with _$BandEditPhoto {
  const factory BandEditPhoto.saved(String url) = SavedBandEditPhoto;
  const factory BandEditPhoto.picked(PickedPhoto photo) = PickedBandEditPhoto;
}

@freezed
abstract class BandEditState with _$BandEditState {
  const factory BandEditState({
    @Default(BandEditStatus.loading) BandEditStatus status,

    /// 서버에서 읽은 값. 바뀐 것이 있는지 이것과 비교한다.
    BandProfileForm? original,

    /// 고치는 중인 값. SNS 주소는 빈 줄도 담는다 (저장할 때 뺀다).
    /// 사진은 [photos], 새 대표 사진은 [profilePhoto]가 들고 저장할 때 주소로 바꿔 넣는다.
    BandProfileForm? form,

    /// 입력이 멈춘 뒤 표시할 이름 형식 오류.
    BandNameProblem? nameProblem,

    /// 고른 시·도의 시·군·구 선택지.
    @Default(AsyncData<List<BandOption>>([]))
    AsyncValue<List<BandOption>> districtOptions,

    /// 새로 고른 대표 사진. null이면 [BandProfileForm.profileImageUrl] 그대로다.
    PickedPhoto? profilePhoto,

    /// `사진 및 영상` 칸 (표시 순서).
    @Default(<BandEditPhoto>[]) List<BandEditPhoto> photos,

    /// 앨범·카메라가 열려 있다. 그사이 다시 열지 않는다.
    @Default(false) bool pickingPhoto,

    /// 방금 사진을 고르지 못한 이유. 화면은 이 값이 생길 때 안내를 띄운다.
    PhotoPickProblem? photoProblem,

    /// 저장 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
    @Default(false) bool saving,

    /// 마지막 저장이 실패한 이유. 화면은 이 값이 생길 때 안내를 띄운다. 입력은 그대로 둔다.
    BandFailureReason? failure,

    /// 저장했다. 화면은 이 값이 생기면 닫는다.
    @Default(false) bool saved,
  }) = _BandEditState;

  const BandEditState._();

  bool get genreCustomSelected =>
      form?.genreCodes.contains(BandDraft.genreCustomCode) ?? false;

  bool get positionCustomSelected =>
      form?.positionCodes.contains(BandDraft.positionCustomCode) ?? false;

  bool get canAddSnsUrl =>
      (form?.snsUrls.length ?? 0) < BandProfileForm.snsUrlMax;

  /// 사진을 고를 수 있다 (대표 사진·사진 칸).
  bool get canPickPhoto => !locked && !pickingPhoto;

  bool get canAddPhoto =>
      canPickPhoto && photos.length < BandProfileForm.photoMax;

  /// 바뀐 것이 있다. 사진은 새로 고른 것이 있거나 순서·개수가 달라졌는지 본다.
  bool get hasChanges {
    final form = this.form;
    final original = this.original;
    if (form == null || original == null) return false;
    return profilePhoto != null ||
        !listEquals(_savedPhotoUrls, original.photoUrls) ||
        photos.any((photo) => photo is PickedBandEditPhoto) ||
        _normalize(form) != _normalize(original);
  }

  List<String?> get _savedPhotoUrls => [
    for (final photo in photos)
      switch (photo) {
        SavedBandEditPhoto(:final url) => url,
        PickedBandEditPhoto() => null,
      },
  ];

  /// 밴드 만들기와 같은 규칙 (docs/api/band-create.md) + SNS 주소는 http·https만.
  bool get valid {
    final form = this.form;
    if (form == null) return false;
    final introduction = form.introduction.trim();
    return validateBandName(form.name) == null &&
        form.genreCodes.isNotEmpty &&
        (!genreCustomSelected ||
            isValidCustomName(form.genreCustomName ?? '')) &&
        form.positionCodes.isNotEmpty &&
        (!positionCustomSelected ||
            isValidCustomName(form.positionCustomName ?? '')) &&
        form.districtCodes.isNotEmpty &&
        introduction.isNotEmpty &&
        introduction.length <= introductionMaxLength &&
        form.snsUrls
            .map((url) => url.trim())
            .where((url) => url.isNotEmpty)
            .every(isValidSnsUrl);
  }

  /// "수정 완료"를 누를 수 있다.
  bool get canSave =>
      status == BandEditStatus.ready &&
      !saving &&
      !saved &&
      !pickingPhoto &&
      hasChanges &&
      valid;

  /// 입력을 바꿀 수 없다: 고칠 값이 없거나, 저장 중이거나, 이미 저장했다.
  bool get locked => status != BandEditStatus.ready || saving || saved;

  /// 비교용: 앞뒤 공백·빈 SNS 줄·고르지 않은 직접입력 값을 뺀다.
  static BandProfileForm _normalize(BandProfileForm form) => form.copyWith(
    name: form.name.trim(),
    genreCustomName: form.genreCodes.contains(BandDraft.genreCustomCode)
        ? form.genreCustomName?.trim()
        : null,
    positionCustomName:
        form.positionCodes.contains(BandDraft.positionCustomCode)
        ? form.positionCustomName?.trim()
        : null,
    introduction: form.introduction.trim(),
    snsUrls: [
      for (final url in form.snsUrls)
        if (url.trim().isNotEmpty) url.trim(),
    ],
    photoUrls: const [],
  );
}

/// 앱 밖 브라우저로 열 수 있는 주소인지 (서버도 http·https만 받는다).
bool isValidSnsUrl(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
}

class BandEditViewModel extends Notifier<BandEditState> {
  BandEditViewModel(this.bandId);

  final int bandId;

  /// 밴드 만들기와 같다: 입력이 이만큼 멈추면 이름 형식을 검사한다.
  static const nameValidationDelay = Duration(milliseconds: 500);

  Timer? _nameValidationTimer;
  int _districtRequest = 0;

  /// 이미 올린 사진 (파일 경로 → 저장소 주소). 올린 뒤 저장이 실패해 다시 누르면 또 올리지 않는다.
  final _uploaded = <String, String>{};

  @override
  BandEditState build() {
    ref.onDispose(() {
      _nameValidationTimer?.cancel();
      _districtRequest++;
    });
    unawaited(_load());
    return const BandEditState();
  }

  /// 현재 값과 그 시·도의 시·군·구를 읽는다. 없는 밴드·팀원 아님은 [BandEditStatus.notEditable].
  Future<void> _load() async {
    BandProfileForm? form;
    var status = BandEditStatus.ready;
    try {
      form = await ref.read(bandProfileRepositoryProvider).fetchForm(bandId);
      if (form == null) status = BandEditStatus.notEditable;
    } on Exception catch (error) {
      if (kDebugMode) debugPrint('[Band] 수정 값 읽기 실패: $error');
      status = BandEditStatus.loadFailed;
    }
    if (!ref.mounted) return;
    state = BandEditState(
      status: status,
      original: form,
      form: form,
      photos: [
        for (final url in form?.photoUrls ?? []) BandEditPhoto.saved(url),
      ],
    );
    if (form != null) await _loadDistricts(form.regionCode);
  }

  /// 읽기에 실패했을 때 "다시 시도".
  Future<void> retryLoad() async {
    if (state.status != BandEditStatus.loadFailed) return;
    state = const BandEditState();
    await _load();
  }

  void _update(BandProfileForm Function(BandProfileForm form) change) {
    final form = state.form;
    if (state.locked || form == null) return;
    state = state.copyWith(form: change(form), failure: null);
  }

  /// 밴드 만들기와 같다: 고치면 이전 안내를 지우고, 입력이 멈추면 형식을 검사한다.
  void changeName(String value) {
    if (state.locked || value == state.form?.name) return;
    _nameValidationTimer?.cancel();
    _update((form) => form.copyWith(name: value));
    state = state.copyWith(nameProblem: null);
    if (value.isEmpty) return;
    _nameValidationTimer = Timer(nameValidationDelay, () {
      if (!ref.mounted) return;
      state = state.copyWith(
        nameProblem: validateBandName(state.form?.name ?? ''),
      );
    });
  }

  void toggleGenre(String code) => _update(
    (form) => form.copyWith(genreCodes: _toggle(form.genreCodes, code)),
  );

  void changeGenreCustomName(String value) =>
      _update((form) => form.copyWith(genreCustomName: value));

  void selectCareerLevel(String code) =>
      _update((form) => form.copyWith(careerLevel: code));

  void togglePosition(String code) => _update(
    (form) => form.copyWith(positionCodes: _toggle(form.positionCodes, code)),
  );

  void changePositionCustomName(String value) =>
      _update((form) => form.copyWith(positionCustomName: value));

  /// 시·도를 바꾸면 그 시·도의 시·군·구를 새로 받고 고른 구는 비운다 (서버는 함께 바꿔 보내야 한다).
  Future<void> selectRegion(String code) async {
    if (state.locked || code == state.form?.regionCode) return;
    _update((form) => form.copyWith(regionCode: code, districtCodes: const []));
    await _loadDistricts(code);
  }

  Future<void> retryDistricts() async {
    final code = state.form?.regionCode;
    final options = state.districtOptions;
    if (state.locked || code == null || options.isLoading) return;
    if (options.asData?.value.isNotEmpty ?? false) return;
    await _loadDistricts(code);
  }

  Future<void> _loadDistricts(String regionCode) async {
    final request = ++_districtRequest;
    state = state.copyWith(districtOptions: const AsyncLoading());
    final options = await AsyncValue.guard(
      () => ref.read(bandRepositoryProvider).fetchDistricts(regionCode),
    );
    // 그사이 다른 시·도를 골랐으면 이전 응답은 버린다.
    if (!ref.mounted || request != _districtRequest) return;
    state = state.copyWith(districtOptions: options);
  }

  /// 밴드 만들기와 같다: 시·도 전체(`ALL`)와 개별 구는 함께 고르지 않는다.
  void toggleDistrict(String code) {
    final options = state.districtOptions.asData?.value;
    if (options == null || !options.any((option) => option.code == code)) {
      return;
    }
    _update((form) {
      final selected = form.districtCodes;
      return form.copyWith(
        districtCodes: code == 'ALL' || selected.contains('ALL')
            ? (selected.contains(code) ? const [] : [code])
            : _toggle(selected, code),
      );
    });
  }

  void changeIntroduction(String value) =>
      _update((form) => form.copyWith(introduction: value));

  /// "+ 링크 추가": 빈 줄을 하나 더한다. 최대 개수면 무시한다.
  void addSnsUrl() {
    if (!state.canAddSnsUrl) return;
    _update((form) => form.copyWith(snsUrls: [...form.snsUrls, '']));
  }

  void changeSnsUrl(int index, String value) => _update(
    (form) => form.copyWith(
      snsUrls: [
        for (final (i, url) in form.snsUrls.indexed) i == index ? value : url,
      ],
    ),
  );

  /// 줄의 ✕.
  void removeSnsUrl(int index) => _update(
    (form) => form.copyWith(
      snsUrls: [
        for (final (i, url) in form.snsUrls.indexed)
          if (i != index) url,
      ],
    ),
  );

  /// "사진 변경하기". 저장할 때 `BAND_PROFILE`로 올린다.
  Future<void> pickProfilePhoto(PhotoSource source) async {
    final photo = await _pick(source);
    if (photo != null) state = state.copyWith(profilePhoto: photo);
  }

  /// 사진 칸의 추가. 저장할 때 `BAND_PHOTO`로 올린다. 최대 개수면 무시한다.
  Future<void> addPhoto(PhotoSource source) async {
    if (!state.canAddPhoto) return;
    final photo = await _pick(source);
    if (photo == null || state.photos.length >= BandProfileForm.photoMax) {
      return;
    }
    state = state.copyWith(
      photos: [...state.photos, BandEditPhoto.picked(photo)],
    );
  }

  /// 사진 칸의 ✕.
  void removePhoto(int index) {
    if (state.locked || index >= state.photos.length) return;
    state = state.copyWith(
      photos: [
        for (final (i, photo) in state.photos.indexed)
          if (i != index) photo,
      ],
      failure: null,
    );
  }

  /// 앨범·카메라에서 사진 한 장을 고른다. 취소·실패면 null이고, 실패 이유는 [BandEditState.photoProblem]에 담는다.
  /// 10MB를 넘거나 받지 않는 형식이면 고르지 않은 것으로 한다 (개인 프로필 사진과 같다).
  Future<PickedPhoto?> _pick(PhotoSource source) async {
    if (!state.canPickPhoto) return null;
    state = state.copyWith(pickingPhoto: true, photoProblem: null);
    PickedPhoto? photo;
    PhotoPickProblem? problem;
    try {
      photo = await ref.read(bandPhotoPickerProvider).pick(source);
    } on PhotoAccessDenied catch (error) {
      problem = error.source == PhotoSource.camera
          ? PhotoPickProblem.cameraDenied
          : PhotoPickProblem.albumDenied;
    } on Exception catch (error) {
      if (kDebugMode) debugPrint('[Band] 사진 고르기 실패: $error');
      problem = PhotoPickProblem.unknown;
    }
    if (photo != null) {
      if (photo.sizeBytes > bandPhotoMaxBytes) {
        problem = PhotoPickProblem.tooLarge;
        photo = null;
      } else if (photo.contentType == null) {
        problem = PhotoPickProblem.unsupportedType;
        photo = null;
      }
    }
    if (!ref.mounted) return null;
    state = state.copyWith(pickingPhoto: false, photoProblem: problem);
    return photo;
  }

  /// "수정 완료". 조건이 맞지 않거나 저장 중·저장 뒤면 무시한다(두 번 눌러도 한 번만 보낸다).
  /// 새로 고른 사진을 먼저 올리고, 받은 주소로 프로필 전체를 보낸다. 업로드가 실패하면 저장하지 않는다.
  /// 권한은 서버가 최종 판단한다. 성공하면 프로필·내 밴드 목록을 다시 읽게 한다
  /// (화면을 먼저 닫아도 알린다).
  Future<void> save() async {
    final current = state;
    final form = current.form;
    if (!current.canSave || form == null) return;
    _nameValidationTimer?.cancel();
    final expiry = ref.read(bandSessionExpiryProvider);
    final generation = expiry.sessionGeneration;
    final revision = ref.read(bandMembersRevisionProvider.notifier);
    state = current.copyWith(saving: true, failure: null);
    var saved = false;
    BandFailureReason? failure;
    try {
      final profileImageUrl = switch (current.profilePhoto) {
        final photo? => await _upload(photo, UploadPurpose.bandProfile),
        null => form.profileImageUrl,
      };
      final photoUrls = <String>[
        for (final photo in current.photos)
          switch (photo) {
            SavedBandEditPhoto(:final url) => url,
            PickedBandEditPhoto(:final photo) => await _upload(
              photo,
              UploadPurpose.bandPhoto,
            ),
          },
      ];
      saved = await ref
          .read(bandProfileRepositoryProvider)
          .updateProfile(
            bandId,
            form.copyWith(
              profileImageUrl: profileImageUrl,
              photoUrls: photoUrls,
            ),
          );
    } on BandFailure catch (error) {
      failure = error.reason;
    } on UploadFailure catch (error) {
      // 원인(주소 발급인지 저장소 업로드인지)은 [Upload]·[API] 로그에 함께 남는다.
      if (kDebugMode) debugPrint('[Band] 사진 업로드 실패, 저장 안 함: $error');
      failure = switch (error.reason) {
        UploadFailureReason.network => BandFailureReason.network,
        UploadFailureReason.rejected => BandFailureReason.photoRejected,
        UploadFailureReason.unknown => BandFailureReason.photoUploadFailed,
      };
    } on Exception catch (error) {
      if (kDebugMode) debugPrint('[Band] 수정 실패: $error');
      failure = BandFailureReason.unknown;
    }
    // 계정이 바뀐 뒤 도착한 이전 계정의 응답은 버린다.
    if (generation != expiry.sessionGeneration) return;
    if (failure == BandFailureReason.userNotFound) expiry.notify('USER_005');
    if (saved) revision.bump();
    if (!ref.mounted) return;
    state = state.copyWith(
      saving: false,
      saved: saved,
      failure: failure,
      // 저장 전에 팀원이 아니게 됐거나 밴드가 없어졌다.
      status: !saved && failure == null
          ? BandEditStatus.notEditable
          : state.status,
    );
  }

  /// 사진을 저장소에 올리고 주소를 돌려준다. [_pick]이 형식을 거른 사진만 담는다.
  Future<String> _upload(PickedPhoto photo, UploadPurpose purpose) async {
    if (_uploaded[photo.path] case final url?) return url;
    final contentType = photo.contentType;
    if (contentType == null) {
      throw const UploadFailure(UploadFailureReason.rejected);
    }
    final url = await ref
        .read(bandUploadRepositoryProvider)
        .uploadImage(
          purpose: purpose,
          path: photo.path,
          sizeBytes: photo.sizeBytes,
          contentType: contentType,
        );
    return _uploaded[photo.path] = url;
  }

  static List<String> _toggle(List<String> codes, String code) =>
      codes.contains(code)
      ? [
          for (final c in codes)
            if (c != code) c,
        ]
      : [...codes, code];
}
