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
import '../../models/band_rules.dart';
import '../../models/created_band.dart';
import '../providers/band_providers.dart';

part 'band_create_view_model.freezed.dart';

/// 온보딩 새 밴드 만들기 화면들(밴드 정보 1 → 밴드 정보 2 → 사진)의 상태와 명령.
/// 사진을 골랐으면 만들기 직전에 `BAND_PROFILE` 용도로 올린다.
///
/// 뒤 화면이 앞 화면 위에 쌓이므로 모두 같은 상태를 본다. 모두 닫히면 정리된다.
final bandCreateViewModelProvider =
    NotifierProvider.autoDispose<BandCreateViewModel, BandCreateState>(
      BandCreateViewModel.new,
    );

@freezed
abstract class BandCreateState with _$BandCreateState {
  const factory BandCreateState({
    @Default('') String name,

    /// 입력이 멈춘 뒤 표시할 이름 형식 오류.
    BandNameProblem? nameProblem,

    /// 고른 순서대로.
    @Default(<String>[]) List<String> genreCodes,
    @Default('') String genreCustomName,

    /// 하나만 고른다.
    String? careerLevel,

    /// 고른 순서대로.
    @Default(<String>[]) List<String> positionCodes,
    @Default('') String positionCustomName,

    /// 시·도 하나.
    String? regionCode,

    @Default(AsyncData<List<BandOption>>([]))
    AsyncValue<List<BandOption>> districtOptions,

    /// 시·군·구를 고른 순서. 시·도 전체는 ALL 하나만 담는다.
    @Default(<String>[]) List<String> districtCodes,

    /// 필수. 최대 200자.
    @Default('') String introduction,

    /// 고른 대표 사진. 없으면 기본 이미지로 만든다.
    PickedPhoto? photo,

    /// 앨범·카메라가 열려 있다. 그사이 다시 열지 않는다.
    @Default(false) bool pickingPhoto,

    /// 방금 사진을 고르지 못한 이유. 화면은 이 값이 생길 때 안내를 띄운다.
    PhotoPickProblem? photoProblem,

    /// 만드는 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
    @Default(false) bool creating,

    /// 마지막 생성이 실패한 이유. 화면은 이 값이 생길 때 안내를 띄운다.
    BandFailureReason? failure,

    /// 만든 밴드 (방 코드 포함). 화면은 이 값이 생기면 방 코드 안내로 넘어간다.
    CreatedBand? created,
  }) = _BandCreateState;

  const BandCreateState._();

  bool get genreCustomSelected =>
      genreCodes.contains(BandDraft.genreCustomCode);

  bool get positionCustomSelected =>
      positionCodes.contains(BandDraft.positionCustomCode);

  /// 밴드 정보 1의 "다음". 유효한 이름, 장르 1개 이상(직접입력이면 그 값도 규칙에 맞게),
  /// 연주 기간 선택.
  bool get canProceedBasics =>
      validateBandName(name) == null &&
      genreCodes.isNotEmpty &&
      (!genreCustomSelected || isValidCustomName(genreCustomName)) &&
      careerLevel != null;

  /// 밴드 정보 2의 "다음". 포지션 1개 이상(직접입력이면 그 값도 규칙에 맞게), 시·도와 시·군·구 선택,
  /// 소개는 1~200자.
  bool get canProceedDetails =>
      positionCodes.isNotEmpty &&
      (!positionCustomSelected || isValidCustomName(positionCustomName)) &&
      regionCode != null &&
      districtCodes.isNotEmpty &&
      introduction.trim().isNotEmpty &&
      introduction.length <= introductionMaxLength;

  /// 생성할 수 있다: 두 정보 화면을 모두 채웠다.
  bool get canCreate => canProceedBasics && canProceedDetails;

  /// 입력을 바꿀 수 없다: 만드는 중이거나 이미 만들었다.
  bool get locked => creating || created != null;

  /// 사진을 고를 수 있다.
  bool get canPickPhoto => !locked && !pickingPhoto;
}

class BandCreateViewModel extends Notifier<BandCreateState> {
  /// 입력이 이만큼 멈추면 이름 형식을 검사한다. 한글을 조합하는 중이나
  /// 글자마다 안내가 깜빡이지 않게 한다.
  static const nameValidationDelay = Duration(milliseconds: 500);

  Timer? _nameValidationTimer;
  int _districtRequest = 0;

  @override
  BandCreateState build() {
    ref.onDispose(() {
      _nameValidationTimer?.cancel();
      _districtRequest++;
    });
    return const BandCreateState();
  }

  void changeName(String value) {
    if (state.locked || value == state.name) return;
    _nameValidationTimer?.cancel();
    state = state.copyWith(name: value, nameProblem: null);
    if (value.isEmpty) return;
    final problem = validateBandName(value);
    if (problem != null) {
      _nameValidationTimer = Timer(nameValidationDelay, () {
        state = state.copyWith(nameProblem: problem);
      });
    }
  }

  /// 장르 칩을 누르면 고르고, 다시 누르면 푼다.
  void toggleGenre(String code) {
    if (state.locked) return;
    state = state.copyWith(genreCodes: _toggle(state.genreCodes, code));
  }

  void changeGenreCustomName(String value) {
    if (state.locked) return;
    state = state.copyWith(genreCustomName: value);
  }

  /// 연주 기간은 하나만. 다른 칩을 누르면 바뀐다.
  void selectCareerLevel(String code) {
    if (state.locked) return;
    state = state.copyWith(careerLevel: code);
  }

  void togglePosition(String code) {
    if (state.locked) return;
    state = state.copyWith(positionCodes: _toggle(state.positionCodes, code));
  }

  void changePositionCustomName(String value) {
    if (state.locked) return;
    state = state.copyWith(positionCustomName: value);
  }

  Future<void> selectRegion(String code) async {
    if (state.locked || code == state.regionCode) return;
    await _loadDistricts(code);
  }

  Future<void> retryDistricts() async {
    final code = state.regionCode;
    final options = state.districtOptions;
    if (state.locked || code == null || options.isLoading) return;
    if (options.asData?.value.isNotEmpty ?? false) return;
    await _loadDistricts(code);
  }

  Future<void> _loadDistricts(String regionCode) async {
    final request = ++_districtRequest;
    final expiry = ref.read(bandSessionExpiryProvider);
    final generation = expiry.sessionGeneration;
    state = state.copyWith(
      regionCode: regionCode,
      districtCodes: const [],
      districtOptions: const AsyncLoading(),
    );
    final options = await AsyncValue.guard(
      () => ref.read(bandRepositoryProvider).fetchDistricts(regionCode),
    );
    // 같은 시·도를 다시 선택한 경우도 이전 조회 응답은 버린다.
    if (!ref.mounted || request != _districtRequest) return;
    if (generation != expiry.sessionGeneration) {
      _nameValidationTimer?.cancel();
      state = const BandCreateState();
      return;
    }
    state = state.copyWith(districtOptions: options);
  }

  void toggleDistrict(String code) {
    final options = state.districtOptions.asData?.value;
    if (state.locked ||
        options == null ||
        !options.any((option) => option.code == code)) {
      return;
    }
    final selected = state.districtCodes;
    if (code == 'ALL' || selected.contains('ALL')) {
      state = state.copyWith(
        districtCodes: selected.contains(code) ? [] : [code],
      );
    } else {
      state = state.copyWith(districtCodes: _toggle(selected, code));
    }
  }

  void changeIntroduction(String value) {
    if (state.locked) return;
    state = state.copyWith(introduction: value);
  }

  /// 앨범·카메라에서 대표 사진을 고른다. 취소하면 이전 사진을 그대로 둔다.
  /// 10MB를 넘거나 받지 않는 형식이면 고르지 않은 것으로 하고 이유를 알린다 (개인 프로필 사진과 같다).
  Future<void> pickPhoto(PhotoSource source) async {
    if (!state.canPickPhoto) return;
    final picking = state.copyWith(pickingPhoto: true, photoProblem: null);
    state = picking;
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
    if (!ref.mounted || !identical(state, picking)) return;
    state = state.copyWith(
      pickingPhoto: false,
      photo: photo ?? state.photo,
      photoProblem: problem,
    );
  }

  /// 이미 올린 사진 (파일 경로 → 저장소 주소). 사진은 올렸는데 생성이 실패해
  /// 다시 누르면 같은 사진을 또 올리지 않는다.
  ({String path, String url})? _uploaded;

  /// 사진 화면의 "다음"(사진 있음)·"건너뛰기". 정보가 다 맞지 않거나 만드는 중·만든 뒤면 무시한다.
  /// 사진을 골랐으면 먼저 올리고 받은 주소로 만든다. 업로드가 실패하면 만들지 않는다.
  /// 대표자 배정·방 코드 발급은 서버가 한다. 성공하면 [BandCreateState.created]에 담는다.
  Future<void> create() async {
    final current = state;
    if (current.locked || !current.canCreate) return;
    final careerLevel = current.careerLevel;
    final regionCode = current.regionCode;
    if (careerLevel == null || regionCode == null) return;
    final expiry = ref.read(bandSessionExpiryProvider);
    final generation = expiry.sessionGeneration;
    final creating = current.copyWith(creating: true, failure: null);
    state = creating;
    CreatedBand? created;
    BandFailureReason? failure;
    try {
      final photo = current.photo;
      final imageUrl = photo == null ? null : await _uploadPhoto(photo);
      created = await ref
          .read(bandRepositoryProvider)
          .createBand(
            BandDraft(
              name: current.name,
              genreCodes: current.genreCodes,
              genreCustomName: current.genreCustomName,
              positionCodes: current.positionCodes,
              positionCustomName: current.positionCustomName,
              careerLevel: careerLevel,
              regionCode: regionCode,
              districtCodes: current.districtCodes,
              introduction: current.introduction,
              profileImageUrl: imageUrl,
            ),
          );
    } on BandFailure catch (error) {
      failure = error.reason;
    } on UploadFailure catch (error) {
      // 원인(주소 발급인지 저장소 업로드인지)은 [Upload]·[API] 로그에 함께 남는다.
      if (kDebugMode) debugPrint('[Band] 사진 업로드 실패, 만들지 않음: $error');
      failure = switch (error.reason) {
        UploadFailureReason.network => BandFailureReason.network,
        UploadFailureReason.rejected => BandFailureReason.photoRejected,
        UploadFailureReason.unknown => BandFailureReason.photoUploadFailed,
      };
    } on Exception catch (error) {
      if (kDebugMode) debugPrint('[Band] 생성 실패: $error');
      failure = BandFailureReason.unknown;
    }
    // 서버가 세션을 끝냈다: 세션 ViewModel이 듣고 토큰을 지운 뒤 로그인 화면으로.
    if (failure == BandFailureReason.userNotFound &&
        generation == expiry.sessionGeneration) {
      expiry.notify('USER_005');
    }
    if (!ref.mounted || !identical(state, creating)) return;
    if (generation != expiry.sessionGeneration) {
      state = const BandCreateState();
      return;
    }
    state = state.copyWith(creating: false, created: created, failure: failure);
  }

  /// 사진을 저장소에 올리고 주소를 돌려준다. [pickPhoto]가 형식을 거른 사진만 담는다.
  Future<String> _uploadPhoto(PickedPhoto photo) async {
    if (_uploaded case (:final path, :final url) when path == photo.path) {
      return url;
    }
    final contentType = photo.contentType;
    if (contentType == null) {
      throw const UploadFailure(UploadFailureReason.rejected);
    }
    final url = await ref
        .read(bandUploadRepositoryProvider)
        .uploadImage(
          purpose: UploadPurpose.bandProfile,
          path: photo.path,
          sizeBytes: photo.sizeBytes,
          contentType: contentType,
        );
    _uploaded = (path: photo.path, url: url);
    return url;
  }

  static List<String> _toggle(List<String> codes, String code) =>
      codes.contains(code)
      ? [
          for (final c in codes)
            if (c != code) c,
        ]
      : [...codes, code];
}
