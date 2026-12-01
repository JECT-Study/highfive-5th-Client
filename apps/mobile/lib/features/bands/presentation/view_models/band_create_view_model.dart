import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../models/band_draft.dart';
import '../../models/band_failure.dart';
import '../../models/band_name_check_result.dart';
import '../../models/band_rules.dart';
import '../../models/created_band.dart';
import '../providers/band_providers.dart';

part 'band_create_view_model.freezed.dart';

/// 온보딩 새 밴드 만들기 화면들(밴드 정보 1 → 밴드 정보 2 → 사진)의 상태와 명령.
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

    /// [name]의 확인 결과. 형식 오류는 입력이 멈추면 검사기가,
    /// 중복 여부는 "중복 확인" 버튼으로 서버가 정한다. 이름을 고치면 null.
    BandNameCheckResult? nameCheck,

    /// "중복 확인"으로 [name]을 서버에 묻는 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
    @Default(false) bool checkingName,

    /// "중복 확인"이 실패한 이유 (연결 실패 등). 화면은 입력칸 아래에 보이고, 버튼을 다시 누를 수 있다.
    /// 생성 실패([failure])와 따로 둔다.
    BandFailureReason? nameCheckFailure,

    /// 고른 순서대로.
    @Default(<String>[]) List<String> genreCodes,
    @Default('') String genreCustomName,

    /// 하나만 고른다.
    String? careerLevel,

    @Default(memberCountMin) int memberCount,

    /// 고른 순서대로.
    @Default(<String>[]) List<String> positionCodes,
    @Default('') String positionCustomName,

    /// 시·도 하나.
    String? regionCode,

    /// 필수. 최대 200자.
    @Default('') String introduction,

    /// 만드는 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
    @Default(false) bool creating,

    /// 마지막 생성이 실패한 이유. 화면은 이 값이 생길 때 안내를 띄운다.
    BandFailureReason? failure,

    /// 만든 밴드 (방 코드 포함). 화면은 이 값이 생기면 방 코드 안내로 넘어간다.
    CreatedBand? created,
  }) = _BandCreateState;

  const BandCreateState._();

  /// "중복 확인"을 누를 수 있다: 형식이 맞고, 아직 서버 결과가 없고, 묻는 중도 아니다.
  bool get canCheckName =>
      validateBandName(name) == null && nameCheck == null && !checkingName;

  bool get nameAvailable => nameCheck == BandNameCheckResult.available;

  bool get genreCustomSelected =>
      genreCodes.contains(BandDraft.genreCustomCode);

  bool get positionCustomSelected =>
      positionCodes.contains(BandDraft.positionCustomCode);

  bool get canDecreaseMemberCount => memberCount > memberCountMin;

  bool get canIncreaseMemberCount => memberCount < memberCountMax;

  /// 밴드 정보 1의 "다음". 이름 확인 통과, 장르 1개 이상(직접입력이면 그 값도 규칙에 맞게),
  /// 연주 기간 선택. 팀원 수는 늘 범위 안이다.
  bool get canProceedBasics =>
      nameAvailable &&
      genreCodes.isNotEmpty &&
      (!genreCustomSelected || isValidCustomName(genreCustomName)) &&
      careerLevel != null;

  /// 밴드 정보 2의 "다음". 포지션 1개 이상(직접입력이면 그 값도 규칙에 맞게), 지역 선택,
  /// 소개는 1~200자 (기능명세서 4 필수. 서버는 선택으로 받는다, docs/api/band-create.md "확인 필요").
  bool get canProceedDetails =>
      positionCodes.isNotEmpty &&
      (!positionCustomSelected || isValidCustomName(positionCustomName)) &&
      regionCode != null &&
      introduction.trim().isNotEmpty &&
      introduction.length <= introductionMaxLength;

  /// 생성할 수 있다: 두 정보 화면을 모두 채웠다.
  bool get canCreate => canProceedBasics && canProceedDetails;

  /// 입력을 바꿀 수 없다: 만드는 중이거나 이미 만들었다.
  bool get locked => creating || created != null;
}

class BandCreateViewModel extends Notifier<BandCreateState> {
  /// 입력이 이만큼 멈추면 이름 형식을 검사한다. 한글을 조합하는 중이나
  /// 글자마다 안내가 깜빡이지 않게 한다.
  static const nameValidationDelay = Duration(milliseconds: 500);

  Timer? _nameValidationTimer;

  @override
  BandCreateState build() {
    ref.onDispose(() => _nameValidationTimer?.cancel());
    return const BandCreateState();
  }

  /// 이름을 고치면 이전 결과는 버리고, 입력이 [nameValidationDelay]만큼 멈추면
  /// 형식(글자·길이)을 검사한다. 서버에는 묻지 않는다 ("중복 확인" 버튼이 [checkName]).
  void changeName(String value) {
    if (state.locked || value == state.name) return;
    _nameValidationTimer?.cancel();
    state = state.copyWith(
      name: value,
      nameCheck: null,
      checkingName: false,
      nameCheckFailure: null,
    );
    if (value.isEmpty) return;
    _nameValidationTimer = Timer(nameValidationDelay, _validateName);
  }

  /// 형식이 틀렸으면 이유를 담는다. 맞으면 그대로 둔다 ("중복 확인"을 누를 수 있다).
  void _validateName() {
    if (!ref.mounted || state.nameCheck != null) return;
    final problem = validateBandName(state.name);
    if (problem != null) state = state.copyWith(nameCheck: problem);
  }

  /// "중복 확인". 형식이 맞을 때만 서버에 묻는다.
  /// 확인하는 사이 이름을 고쳤으면 늦게 온 결과는 버린다.
  Future<void> checkName() async {
    if (!state.canCheckName || state.locked) return;
    _nameValidationTimer?.cancel();
    final name = state.name;
    state = state.copyWith(checkingName: true, nameCheckFailure: null);
    BandNameCheckResult? result;
    BandFailureReason? failure;
    try {
      result = await ref.read(bandRepositoryProvider).checkName(name);
    } on BandFailure catch (error) {
      failure = error.reason;
    }
    // 그 사이 이름을 고쳤다: 이 결과는 옛 이름 것이다.
    if (!ref.mounted || state.name != name) return;
    state = state.copyWith(
      checkingName: false,
      nameCheck: result,
      nameCheckFailure: failure,
    );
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

  void decreaseMemberCount() {
    if (state.locked || !state.canDecreaseMemberCount) return;
    state = state.copyWith(memberCount: state.memberCount - 1);
  }

  void increaseMemberCount() {
    if (state.locked || !state.canIncreaseMemberCount) return;
    state = state.copyWith(memberCount: state.memberCount + 1);
  }

  void togglePosition(String code) {
    if (state.locked) return;
    state = state.copyWith(positionCodes: _toggle(state.positionCodes, code));
  }

  void changePositionCustomName(String value) {
    if (state.locked) return;
    state = state.copyWith(positionCustomName: value);
  }

  /// 활동 지역(시·도)은 하나만.
  void selectRegion(String code) {
    if (state.locked) return;
    state = state.copyWith(regionCode: code);
  }

  void changeIntroduction(String value) {
    if (state.locked) return;
    state = state.copyWith(introduction: value);
  }

  /// 사진 화면의 "건너뛰기". 정보가 다 맞지 않거나 만드는 중·만든 뒤면 무시한다.
  /// 대표자 배정·방 코드 발급은 서버가 한다. 성공하면 [BandCreateState.created]에 담는다.
  ///
  /// 밴드 사진 업로드 용도(`purpose`)가 서버에 아직 없어 사진 없이(`null`) 만든다
  /// (docs/api/band-create.md "확인 필요").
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
              memberCount: current.memberCount,
              regionCode: regionCode,
              introduction: current.introduction,
            ),
          );
    } on BandFailure catch (error) {
      failure = error.reason;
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
    state = state.copyWith(
      creating: false,
      created: created,
      failure: failure,
      // 그 사이 다른 밴드가 가져갔다: 밴드 정보 1에서 다시 확인해야 한다.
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
