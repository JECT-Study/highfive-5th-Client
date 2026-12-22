import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../../core/sdk/photo_picker.dart';
import '../../../uploads/models/upload_failure.dart';
import '../../../uploads/models/upload_purpose.dart';
import '../../models/next_step.dart';
import '../../models/nickname_check_result.dart';
import '../../../../core/sdk/photo_pick_problem.dart';
import '../../models/profile_draft.dart';
import '../../models/profile_failure.dart';
import '../../models/profile_rules.dart';
import '../providers/profile_providers.dart';
import '../providers/session_providers.dart';
import 'session_view_model.dart';

part 'profile_view_model.freezed.dart';

/// 온보딩 개인 프로필 두 화면(정보 입력 → 사진)의 상태와 명령.
///
/// 사진 화면은 정보 화면 위에 쌓이므로 두 화면이 같은 상태를 본다.
/// 둘 다 닫히면(저장 성공·로그아웃) 정리된다.
///
/// 프로필을 이미 저장했으면(밴드 시작에서 "이전"으로 돌아왔다) 저장된 값을 서버에서 읽어 채운다.
final profileViewModelProvider =
    NotifierProvider.autoDispose<ProfileViewModel, ProfileState>(
      ProfileViewModel.new,
    );

@freezed
abstract class ProfileState with _$ProfileState {
  const factory ProfileState({
    /// 저장된 프로필을 읽는 중. 화면은 입력 대신 로딩을 보인다.
    @Default(false) bool loadingSaved,

    /// 저장된 프로필을 읽지 못한 이유. 화면은 "다시 시도"를 보인다.
    ProfileFailureReason? loadFailure,

    /// 읽어 온 저장된 프로필. 고치는 중이 아니거나 아직 못 읽었으면 null.
    /// [hasChanges]가 지금 입력과 비교한다.
    ProfileDraft? original,

    @Default('') String nickname,

    /// [nickname]의 확인 결과. 형식 오류는 입력이 멈추면 검사기가,
    /// 중복 여부는 "중복 확인" 버튼으로 서버가 정한다. 닉네임을 고치면 null.
    NicknameCheckResult? nicknameCheck,

    /// "중복 확인"으로 [nickname]을 서버에 묻는 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
    @Default(false) bool checkingNickname,

    /// "중복 확인"이 실패한 이유 (연결 실패 등). 화면은 입력칸 아래에 보이고, 버튼을 다시 누를 수 있다.
    /// 저장 실패([failure])와 따로 둔다.
    ProfileFailureReason? nicknameCheckFailure,

    /// 고른 순서대로.
    @Default(<String>[]) List<String> genreCodes,
    @Default('') String genreCustomName,
    @Default(<String>[]) List<String> positionCodes,
    @Default('') String positionCustomName,

    /// 고른 프로필 사진. 없으면 [savedImageUrl], 그것도 없으면 기본 이미지 (건너뛰기).
    PickedPhoto? photo,

    /// 이미 저장된 프로필 사진 주소. 새 사진을 고르지 않으면 이것을 그대로 다시 저장한다.
    String? savedImageUrl,

    /// 사진 선택기가 열려 있다. 다시 열리지 않는다.
    @Default(false) bool pickingPhoto,

    /// 마지막 사진 고르기가 실패한 이유. 화면은 이 값이 생길 때 안내를 띄운다.
    PhotoPickProblem? photoProblem,

    /// 저장 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
    @Default(false) bool saving,

    /// 마지막 저장이 실패한 이유. 화면은 이 값이 생길 때 안내를 띄운다.
    ProfileFailureReason? failure,

    /// 저장했다. 화면은 이 값이 생기면 밴드 시작으로 간다.
    @Default(false) bool saved,
  }) = _ProfileState;

  const ProfileState._();

  /// "중복 확인"을 누를 수 있다: 형식이 맞고, 아직 서버 결과가 없고, 묻는 중도 아니다.
  bool get canCheckNickname =>
      validateNickname(nickname) == null &&
      nicknameCheck == null &&
      !checkingNickname;

  bool get nicknameAvailable => nicknameCheck == NicknameCheckResult.available;

  /// 보여 줄 사진이 있다 (새로 고른 것이나 저장된 것). 없으면 "건너뛰기"다.
  bool get hasPhoto => photo != null || savedImageUrl != null;

  bool get genreCustomSelected =>
      genreCodes.contains(ProfileDraft.genreCustomCode);

  bool get positionCustomSelected =>
      positionCodes.contains(ProfileDraft.positionCustomCode);

  /// 읽어 온 저장된 프로필([original])에서 바뀐 것이 있다. 수정 화면을 닫을 때 물어볼지 정한다.
  /// 고른 순서만 바뀐 것과, 고르지 않은 직접입력 칸에 남은 글자는 바뀐 것으로 보지 않는다.
  bool get hasChanges {
    final original = this.original;
    if (original == null) return false;
    return nickname != original.nickname ||
        !_sameCodes(genreCodes, original.genreCodes) ||
        !_sameCodes(positionCodes, original.positionCodes) ||
        (genreCustomSelected &&
            genreCustomName.trim() !=
                (original.genreCustomName ?? '').trim()) ||
        (positionCustomSelected &&
            positionCustomName.trim() !=
                (original.positionCustomName ?? '').trim()) ||
        photo != null;
  }

  static bool _sameCodes(List<String> a, List<String> b) =>
      a.length == b.length && a.toSet().containsAll(b);

  /// 정보 화면의 "다음". 닉네임 확인 통과, 장르·포지션 1개 이상,
  /// 직접입력을 골랐으면 그 값도 규칙에 맞아야 한다.
  bool get canProceed =>
      nicknameAvailable &&
      genreCodes.isNotEmpty &&
      positionCodes.isNotEmpty &&
      (!genreCustomSelected || isValidCustomName(genreCustomName)) &&
      (!positionCustomSelected || isValidCustomName(positionCustomName));
}

class ProfileViewModel extends Notifier<ProfileState> {
  /// 입력이 이만큼 멈추면 닉네임 형식을 검사한다. 한글을 조합하는 중이나
  /// 글자마다 안내가 깜빡이지 않게 한다.
  static const nicknameValidationDelay = Duration(milliseconds: 500);

  Timer? _nicknameValidationTimer;
  late bool Function() _isCurrentDraft;

  @override
  ProfileState build() {
    // 두 프로필 화면이 함께 구독하는 동안에도 계정이 바뀌면 초안과 사진 주소를 지운다.
    final sessions = ref.watch(sessionRepositoryProvider);
    final generation = ref.watch(
      sessionProvider.select((_) => sessions.sessionGeneration),
    );
    final owner = ref;
    _isCurrentDraft = () =>
        owner.mounted && sessions.sessionGeneration == generation;
    _uploaded = null;
    ref.onDispose(() => _nicknameValidationTimer?.cancel());
    // 프로필 단계를 지났다: 이미 저장한 프로필을 고치러 왔다.
    final nextStep = ref.read(sessionProvider).value?.nextStep;
    if (nextStep == null || nextStep == NextStep.profile) {
      return const ProfileState();
    }
    unawaited(_loadSaved());
    return const ProfileState(loadingSaved: true);
  }

  /// 저장된 프로필로 입력을 채운다. 자기 닉네임은 서버 확인에서 "사용 가능"이라 확인을 통과한 것으로 둔다.
  Future<void> _loadSaved() async {
    final isCurrent = _isCurrentDraft;
    ProfileDraft? saved;
    ProfileFailureReason? failure;
    try {
      saved = await ref.read(profileRepositoryProvider).fetchSavedProfile();
    } on ProfileFailure catch (error) {
      failure = error.reason;
    }
    if (!isCurrent()) return;
    // 서버가 회원이 없다고 했다: 토큰을 지우고 로그인 화면으로.
    if (failure == ProfileFailureReason.userNotFound) {
      await ref.read(sessionProvider.notifier).signOut();
      return;
    }
    state = switch (saved) {
      null => state.copyWith(loadingSaved: false, loadFailure: failure),
      final saved => state.copyWith(
        loadingSaved: false,
        original: saved,
        nickname: saved.nickname,
        nicknameCheck: NicknameCheckResult.available,
        genreCodes: saved.genreCodes,
        genreCustomName: saved.genreCustomName ?? '',
        positionCodes: saved.positionCodes,
        positionCustomName: saved.positionCustomName ?? '',
        savedImageUrl: saved.profileImageUrl,
      ),
    };
  }

  /// 저장된 프로필을 다시 읽는다 (읽기 실패의 "다시 시도").
  Future<void> retryLoad() async {
    if (state.loadingSaved || state.loadFailure == null) return;
    state = state.copyWith(loadingSaved: true, loadFailure: null);
    await _loadSaved();
  }

  /// 닉네임을 고치면 이전 결과는 버리고, 입력이 [nicknameValidationDelay]만큼 멈추면
  /// 형식(글자·길이)을 검사한다. 서버에는 묻지 않는다 ("중복 확인" 버튼이 [checkNickname]).
  void changeNickname(String value) {
    if (state.saving || value == state.nickname) return;
    _nicknameValidationTimer?.cancel();
    state = state.copyWith(
      nickname: value,
      nicknameCheck: null,
      checkingNickname: false,
      nicknameCheckFailure: null,
    );
    if (value.isEmpty) return;
    _nicknameValidationTimer = Timer(
      nicknameValidationDelay,
      _validateNickname,
    );
  }

  /// 형식이 틀렸으면 이유를 담는다. 맞으면 그대로 둔다 ("중복 확인"을 누를 수 있다).
  void _validateNickname() {
    if (!ref.mounted || state.nicknameCheck != null) return;
    final problem = validateNickname(state.nickname);
    if (problem != null) state = state.copyWith(nicknameCheck: problem);
  }

  /// "중복 확인". 형식이 맞을 때만 서버에 묻는다.
  /// 확인하는 사이 닉네임을 고쳤으면 늦게 온 결과는 버린다.
  Future<void> checkNickname() async {
    if (!state.canCheckNickname || state.saving) return;
    _nicknameValidationTimer?.cancel();
    final isCurrent = _isCurrentDraft;
    final nickname = state.nickname;
    state = state.copyWith(checkingNickname: true, nicknameCheckFailure: null);
    NicknameCheckResult? result;
    ProfileFailureReason? failure;
    try {
      result = await ref
          .read(profileRepositoryProvider)
          .checkNickname(nickname);
    } on ProfileFailure catch (error) {
      failure = error.reason;
    }
    // 그 사이 닉네임을 고쳤다: 이 결과는 옛 닉네임 것이다.
    if (!isCurrent() || state.nickname != nickname) return;
    state = state.copyWith(
      checkingNickname: false,
      nicknameCheck: result,
      nicknameCheckFailure: failure,
    );
  }

  /// 장르 칩을 누르면 고르고, 다시 누르면 푼다.
  void toggleGenre(String code) {
    if (state.saving) return;
    state = state.copyWith(genreCodes: _toggle(state.genreCodes, code));
  }

  void togglePosition(String code) {
    if (state.saving) return;
    state = state.copyWith(positionCodes: _toggle(state.positionCodes, code));
  }

  void changeGenreCustomName(String value) {
    if (state.saving) return;
    state = state.copyWith(genreCustomName: value);
  }

  void changePositionCustomName(String value) {
    if (state.saving) return;
    state = state.copyWith(positionCustomName: value);
  }

  /// 앨범·카메라에서 사진을 고른다. 취소하면 이전 사진을 그대로 둔다.
  /// 10MB를 넘거나 받지 않는 형식이면 고르지 않은 것으로 하고 이유를 알린다.
  Future<void> pickPhoto(PhotoSource source) async {
    if (state.saving || state.pickingPhoto) return;
    final isCurrent = _isCurrentDraft;
    state = state.copyWith(pickingPhoto: true, photoProblem: null);
    PickedPhoto? photo;
    PhotoPickProblem? problem;
    try {
      photo = await ref.read(photoPickerProvider).pick(source);
    } on PhotoAccessDenied catch (error) {
      problem = error.source == PhotoSource.camera
          ? PhotoPickProblem.cameraDenied
          : PhotoPickProblem.albumDenied;
    } on Exception catch (error) {
      if (kDebugMode) debugPrint('[Profile] 사진 고르기 실패: $error');
      problem = PhotoPickProblem.unknown;
    }
    if (photo != null) {
      if (photo.sizeBytes > profilePhotoMaxBytes) {
        problem = PhotoPickProblem.tooLarge;
        photo = null;
      } else if (photo.contentType == null) {
        problem = PhotoPickProblem.unsupportedType;
        photo = null;
      }
    }
    if (!isCurrent()) return;
    state = state.copyWith(
      pickingPhoto: false,
      photo: photo ?? state.photo,
      photoProblem: problem,
    );
  }

  /// 이미 올린 사진 (파일 경로 → 저장소 주소). 사진은 올렸는데 저장이 실패해
  /// 다시 누르면 같은 사진을 또 올리지 않는다.
  ({String path, String url})? _uploaded;

  /// 사진 화면의 "다음"·"건너뛰기". 정보가 다 맞지 않거나 저장 중이면 무시한다.
  /// 사진을 골랐으면 먼저 저장소에 올리고, 받은 주소로 프로필을 저장한다.
  /// 새로 고르지 않았으면 저장된 사진 주소를 그대로 보낸다.
  /// 성공하면 세션의 `nextStep`을 바꾸고 [ProfileState.saved]를 켠다 (화면이 밴드 시작으로 간다).
  Future<void> save() async {
    final current = state;
    if (current.saving || !current.canProceed) return;
    final isCurrent = _isCurrentDraft;
    if (!isCurrent() || ref.read(sessionProvider).value == null) return;
    final session = ref.read(sessionProvider.notifier);
    state = current.copyWith(saving: true, failure: null);
    ProfileFailureReason? failure;
    try {
      final photo = current.photo;
      var imageUrl = current.savedImageUrl;
      if (photo != null) {
        imageUrl = await _uploadPhoto(photo);
        if (!isCurrent()) return;
        _uploaded = (path: photo.path, url: imageUrl);
      }
      final draft = ProfileDraft(
        nickname: current.nickname,
        genreCodes: current.genreCodes,
        genreCustomName: current.genreCustomName,
        positionCodes: current.positionCodes,
        positionCustomName: current.positionCustomName,
        profileImageUrl: imageUrl,
      );
      final nextStep = await ref
          .read(profileRepositoryProvider)
          .saveProfile(draft);
      if (!isCurrent()) return;
      await session.updateNextStep(nextStep);
    } on ProfileFailure catch (error) {
      failure = error.reason;
    } on UploadFailure catch (error) {
      // 원인(주소 발급인지 저장소 업로드인지)은 [Upload]·[API] 로그에 함께 남는다.
      if (kDebugMode) debugPrint('[Profile] 사진 업로드 실패, 저장 안 함: $error');
      failure = switch (error.reason) {
        UploadFailureReason.network => ProfileFailureReason.network,
        UploadFailureReason.rejected => ProfileFailureReason.photoRejected,
        UploadFailureReason.unknown => ProfileFailureReason.photoUploadFailed,
      };
    } on Exception catch (error) {
      if (kDebugMode) debugPrint('[Profile] 저장 실패: $error');
      failure = ProfileFailureReason.unknown;
    }
    if (!isCurrent()) return;
    switch (failure) {
      // 서버가 세션을 끝냈다: 토큰을 지우고 로그인 화면으로.
      case ProfileFailureReason.userNotFound:
        await session.signOut();
      // 약관을 건너뛰었다: 로그인 화면의 약관 시트로.
      case ProfileFailureReason.termsRequired:
        await session.updateNextStep(NextStep.terms);
      case _:
    }
    // 성공: [ProfileState.saved]로 화면이 밴드 시작으로 간다 (세션이 홈이 되면 라우터가 먼저 옮긴다).
    // 실패: 버튼을 풀어 둔다.
    if (!isCurrent()) return;
    state = state.copyWith(
      saving: false,
      failure: failure,
      saved: failure == null,
      // 그 사이 다른 사람이 가져갔다: 정보 화면에서 다시 확인해야 한다.
      nicknameCheck: failure == ProfileFailureReason.nicknameTaken
          ? NicknameCheckResult.duplicated
          : state.nicknameCheck,
    );
  }

  /// 사진을 저장소에 올리고 주소를 돌려준다. [pickPhoto]가 형식을 거른 사진만 담으므로
  /// [PickedPhoto.contentType]이 비어 있으면 올리지 않는다.
  Future<String> _uploadPhoto(PickedPhoto photo) async {
    if (_uploaded case (:final path, :final url) when path == photo.path) {
      return url;
    }
    final contentType = photo.contentType;
    if (contentType == null) {
      throw const UploadFailure(UploadFailureReason.rejected);
    }
    return ref
        .read(uploadRepositoryProvider)
        .uploadImage(
          purpose: UploadPurpose.userProfile,
          path: photo.path,
          sizeBytes: photo.sizeBytes,
          contentType: contentType,
        );
  }

  static List<String> _toggle(List<String> codes, String code) =>
      codes.contains(code)
      ? [
          for (final c in codes)
            if (c != code) c,
        ]
      : [...codes, code];
}
