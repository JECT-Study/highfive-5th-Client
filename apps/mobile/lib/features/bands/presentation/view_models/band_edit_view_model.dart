import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../models/band_draft.dart';
import '../../models/band_failure.dart';
import '../../models/band_name_check_result.dart';
import '../../models/band_profile_form.dart';
import '../../models/band_rules.dart';
import '../providers/band_profile_providers.dart';
import '../providers/band_providers.dart';

part 'band_edit_view_model.freezed.dart';

/// 밴드 [bandId] 프로필 수정 화면(기능명세서 50)의 상태와 명령. 화면을 닫으면 정리된다.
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

@freezed
abstract class BandEditState with _$BandEditState {
  const factory BandEditState({
    @Default(BandEditStatus.loading) BandEditStatus status,

    /// 서버에서 읽은 값. 바뀐 것이 있는지 이것과 비교한다.
    BandProfileForm? original,

    /// 고치는 중인 값. SNS 주소는 빈 줄도 담는다 (저장할 때 뺀다).
    BandProfileForm? form,

    /// 바꾼 이름의 확인 결과. 이름을 고치면 null. 원래 이름이면 확인하지 않는다.
    BandNameCheckResult? nameCheck,
    @Default(false) bool checkingName,
    BandFailureReason? nameCheckFailure,

    /// 방금 지운 SNS 주소와 자리. "되돌리기"가 쓴다. 다른 SNS 입력을 하면 버린다.
    ({int index, String url})? removedSnsUrl,

    /// 저장 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
    @Default(false) bool saving,

    /// 마지막 저장이 실패한 이유. 화면은 이 값이 생길 때 안내를 띄운다. 입력은 그대로 둔다.
    BandFailureReason? failure,

    /// 저장했다. 화면은 이 값이 생기면 닫는다.
    @Default(false) bool saved,
  }) = _BandEditState;

  const BandEditState._();

  bool get nameChanged => form?.name != original?.name;

  /// 이름을 안 바꿨거나, 바꾼 이름이 "중복 확인"을 통과했다.
  bool get nameOk => !nameChanged || nameCheck == BandNameCheckResult.available;

  /// "중복 확인"을 누를 수 있다: 바꾼 이름의 형식이 맞고, 아직 결과가 없고, 묻는 중도 아니다.
  bool get canCheckName =>
      nameChanged &&
      validateBandName(form?.name ?? '') == null &&
      nameCheck == null &&
      !checkingName;

  bool get genreCustomSelected =>
      form?.genreCodes.contains(BandDraft.genreCustomCode) ?? false;

  bool get positionCustomSelected =>
      form?.positionCodes.contains(BandDraft.positionCustomCode) ?? false;

  bool get canAddSnsUrl =>
      (form?.snsUrls.length ?? 0) < BandProfileForm.snsUrlMax;

  /// 보낼 값: 앞뒤 공백·빈 SNS 줄을 빼고, 고르지 않은 직접입력 값은 null로.
  BandProfileForm? get request => form == null ? null : _normalize(form!);

  /// 읽은 값에서 바뀐 것이 있다.
  bool get hasChanges => original != null && request != _normalize(original!);

  /// 생성과 같은 규칙 (docs/api/band-create.md) + SNS 주소는 http·https만.
  bool get valid {
    final value = request;
    if (value == null) return false;
    return value.genreCodes.isNotEmpty &&
        (!genreCustomSelected ||
            isValidCustomName(value.genreCustomName ?? '')) &&
        value.positionCodes.isNotEmpty &&
        (!positionCustomSelected ||
            isValidCustomName(value.positionCustomName ?? '')) &&
        value.introduction.isNotEmpty &&
        value.introduction.length <= introductionMaxLength &&
        value.snsUrls.every(isValidSnsUrl);
  }

  /// "수정 완료"를 누를 수 있다.
  bool get canSave =>
      status == BandEditStatus.ready &&
      !saving &&
      !saved &&
      hasChanges &&
      valid &&
      nameOk;

  /// 입력을 바꿀 수 없다: 고칠 값이 없거나, 저장 중이거나, 이미 저장했다.
  bool get locked => status != BandEditStatus.ready || saving || saved;

  static BandProfileForm _normalize(BandProfileForm form) {
    final genreCustom = form.genreCodes.contains(BandDraft.genreCustomCode);
    final positionCustom = form.positionCodes.contains(
      BandDraft.positionCustomCode,
    );
    return form.copyWith(
      genreCustomName: genreCustom ? form.genreCustomName?.trim() : null,
      positionCustomName: positionCustom
          ? form.positionCustomName?.trim()
          : null,
      introduction: form.introduction.trim(),
      snsUrls: [
        for (final url in form.snsUrls)
          if (url.trim().isNotEmpty) url.trim(),
      ],
    );
  }
}

/// 앱 밖 브라우저로 열 수 있는 주소인지. 칩 이름은 서버가 정한다 (docs/api/band-profile.md).
bool isValidSnsUrl(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
}

class BandEditViewModel extends Notifier<BandEditState> {
  BandEditViewModel(this.bandId);

  final int bandId;

  /// 생성과 같다: 입력이 이만큼 멈추면 이름 형식을 검사한다.
  static const nameValidationDelay = Duration(milliseconds: 500);

  Timer? _nameValidationTimer;

  @override
  BandEditState build() {
    ref.onDispose(() => _nameValidationTimer?.cancel());
    unawaited(_load());
    return const BandEditState();
  }

  /// 현재 값을 읽는다. 없는 밴드·팀원 아님은 [BandEditStatus.notEditable].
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
    state = BandEditState(status: status, original: form, form: form);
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

  /// 생성과 같다: 고치면 이전 결과를 버리고, 입력이 멈추면 형식을 검사한다.
  /// 원래 이름으로 돌아오면 확인할 필요가 없다.
  void changeName(String value) {
    if (state.locked || value == state.form?.name) return;
    _nameValidationTimer?.cancel();
    _update((form) => form.copyWith(name: value));
    state = state.copyWith(
      nameCheck: null,
      checkingName: false,
      nameCheckFailure: null,
    );
    if (value.isEmpty || !state.nameChanged) return;
    _nameValidationTimer = Timer(nameValidationDelay, _validateName);
  }

  void _validateName() {
    if (!ref.mounted || state.nameCheck != null || !state.nameChanged) return;
    final problem = validateBandName(state.form?.name ?? '');
    if (problem != null) state = state.copyWith(nameCheck: problem);
  }

  /// "중복 확인". 바꾼 이름만 서버에 묻는다. 그사이 이름을 고쳤으면 늦게 온 결과는 버린다.
  Future<void> checkName() async {
    final name = state.form?.name;
    if (!state.canCheckName || state.locked || name == null) return;
    _nameValidationTimer?.cancel();
    state = state.copyWith(checkingName: true, nameCheckFailure: null);
    BandNameCheckResult? result;
    BandFailureReason? failure;
    try {
      result = await ref.read(bandRepositoryProvider).checkName(name);
    } on BandFailure catch (error) {
      failure = error.reason;
    }
    if (!ref.mounted || state.form?.name != name) return;
    state = state.copyWith(
      checkingName: false,
      nameCheck: result,
      nameCheckFailure: failure,
    );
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

  void selectRegion(String code) =>
      _update((form) => form.copyWith(regionCode: code));

  void changeIntroduction(String value) =>
      _update((form) => form.copyWith(introduction: value));

  /// "+ 링크 추가": 빈 줄을 하나 더한다. 최대 개수면 무시한다.
  void addSnsUrl() {
    if (!state.canAddSnsUrl) return;
    _update((form) => form.copyWith(snsUrls: [...form.snsUrls, '']));
    state = state.copyWith(removedSnsUrl: null);
  }

  void changeSnsUrl(int index, String value) {
    _update(
      (form) => form.copyWith(
        snsUrls: [
          for (final (i, url) in form.snsUrls.indexed) i == index ? value : url,
        ],
      ),
    );
    state = state.copyWith(removedSnsUrl: null);
  }

  /// ✕. 지운 주소는 "되돌리기"를 위해 잠깐 기억한다. 빈 줄은 기억하지 않는다.
  void removeSnsUrl(int index) {
    final urls = state.form?.snsUrls;
    if (state.locked || urls == null || index >= urls.length) return;
    final url = urls[index];
    _update(
      (form) => form.copyWith(
        snsUrls: [
          for (final (i, url) in form.snsUrls.indexed)
            if (i != index) url,
        ],
      ),
    );
    state = state.copyWith(
      removedSnsUrl: url.trim().isEmpty ? null : (index: index, url: url),
    );
  }

  /// 방금 지운 주소를 원래 자리에 되돌린다.
  void undoRemoveSnsUrl() {
    final removed = state.removedSnsUrl;
    if (removed == null || !state.canAddSnsUrl) return;
    _update((form) {
      final urls = [...form.snsUrls];
      urls.insert(removed.index.clamp(0, urls.length), removed.url);
      return form.copyWith(snsUrls: urls);
    });
    state = state.copyWith(removedSnsUrl: null);
  }

  /// 사진·영상 칸의 ✕. 새로 올리기는 밴드 업로드 용도가 서버에 생기면 붙인다
  /// (docs/api/band-profile.md "백엔드에 확인할 것" 8).
  void removeMedia(int index) => _update(
    (form) => form.copyWith(
      media: [
        for (final (i, media) in form.media.indexed)
          if (i != index) media,
      ],
    ),
  );

  /// "수정 완료". 조건이 맞지 않거나 저장 중·저장 뒤면 무시한다(두 번 눌러도 한 번만 보낸다).
  /// 권한·이름 중복은 서버가 최종 판단한다. 성공하면 프로필과 내 밴드 목록을 다시 읽게 한다.
  Future<void> save() async {
    final request = state.request;
    if (!state.canSave || request == null) return;
    state = state.copyWith(saving: true, failure: null);
    var saved = false;
    BandFailureReason? failure;
    try {
      saved = await ref
          .read(bandProfileRepositoryProvider)
          .updateProfile(bandId, request);
    } on BandFailure catch (error) {
      failure = error.reason;
    } on Exception catch (error) {
      if (kDebugMode) debugPrint('[Band] 수정 실패: $error');
      failure = BandFailureReason.unknown;
    }
    if (failure == BandFailureReason.userNotFound) {
      ref.read(bandSessionExpiryProvider).notify('USER_005');
    }
    if (saved) {
      ref
        ..invalidate(bandProfileProvider(bandId))
        ..invalidate(myBandsProvider);
    }
    if (!ref.mounted) return;
    state = state.copyWith(
      saving: false,
      saved: saved,
      failure: failure,
      // 저장 전에 팀원이 아니게 됐거나 밴드가 없어졌다.
      status: !saved && failure == null
          ? BandEditStatus.notEditable
          : state.status,
      // 그사이 다른 밴드가 이 이름을 가져갔다: 다시 확인해야 한다.
      nameCheck: failure == BandFailureReason.nameTaken
          ? BandNameCheckResult.duplicated
          : state.nameCheck,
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
