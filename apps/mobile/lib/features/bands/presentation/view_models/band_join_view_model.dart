import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../models/band_failure.dart';
import '../../models/band_preview.dart';
import '../../models/joined_band.dart';
import '../../models/band_rules.dart';
import '../providers/band_providers.dart';

part 'band_join_view_model.freezed.dart';

/// 온보딩 밴드 시작의 "코드로 합류하기"와 "이 밴드가 맞나요?" 시트의 상태와 명령
/// (기능명세서 5, docs/api/band-join.md).
///
/// 코드 입력 → [BandJoinViewModel.confirmCode]로 밴드를 찾아 시트 열기 → 시트에서 [BandJoinViewModel.join].
/// 밴드 시작 화면이 닫히면 정리된다.
final bandJoinViewModelProvider =
    NotifierProvider.autoDispose<BandJoinViewModel, BandJoinState>(
      BandJoinViewModel.new,
    );

/// 링크를 열 때마다 온보딩 입력·이전 초대와 분리한 상태를 사용한다.
final bandInviteViewModelProvider = NotifierProvider.autoDispose
    .family<BandJoinViewModel, BandJoinState, Object>(
      (_) => BandJoinViewModel(),
    );

@freezed
abstract class BandJoinState with _$BandJoinState {
  const factory BandJoinState({
    /// 대문자·영문·숫자로 맞춘 입력 (최대 4자리).
    @Default('') String code,

    /// 입력칸 아래 빨간 안내의 이유 (없는 코드·이미 합류…). 코드를 고치면 지운다.
    BandFailureReason? codeFailure,

    /// 코드로 밴드를 찾는 중. 밴드 시작의 "다음"은 로딩으로 보이고 다시 눌리지 않는다.
    @Default(false) bool previewing,

    /// 코드로 찾은 밴드. 확인 시트와 합류 완료 팝업이 요약으로 보인다.
    BandPreview? band,

    /// 확인 시트가 열려 있다. 화면은 이 값이 켜지면 시트를 열고, 꺼지면 닫는다.
    /// 켜져 있으면 [band]가 있다.
    @Default(false) bool confirming,

    /// 합류하는 중. 시트의 "다음"은 로딩으로 보이고 다시 눌리지 않는다.
    @Default(false) bool joining,

    /// 시트에서 합류가 실패한 이유 (연결 실패 등). 화면은 이 값이 생길 때 안내를 띄운다.
    /// 없는 코드·이미 합류는 시트를 닫고 [codeFailure]로 옮긴다.
    BandFailureReason? joinFailure,

    /// 합류한 밴드. 화면은 이 값이 생기면 홈으로 넘어가 합류 완료 팝업을 띄운다.
    JoinedBand? joined,
  }) = _BandJoinState;

  const BandJoinState._();

  /// 밴드 시작의 "다음": 4자리가 다 찼고, 찾는 중·시트를 연 상태가 아니고, 고칠 안내가 없다.
  bool get canConfirm =>
      isCompleteInviteCode(code) &&
      !previewing &&
      !confirming &&
      codeFailure == null;

  /// 입력을 바꿀 수 없다: 밴드를 찾는 중이거나, 시트를 열었거나, 이미 합류했다.
  bool get locked => previewing || confirming || joined != null;
}

class BandJoinViewModel extends Notifier<BandJoinState> {
  @override
  BandJoinState build() => const BandJoinState();

  /// 입력을 방 코드 모양으로 맞춰 담는다. 코드를 고치면 이전 안내는 지운다.
  void changeCode(String value) {
    if (state.locked) return;
    final code = normalizeInviteCode(value);
    if (code == state.code) return;
    state = state.copyWith(code: code, codeFailure: null);
  }

  /// 링크에서는 입력을 보정하지 않는다. 합류 응답을 놓친 경우에도 다시 조회부터 한다.
  Future<void> previewInvite(String code) async {
    if (state.previewing || state.joining || state.joined != null) return;
    if (!isCompleteInviteCode(code)) {
      state = const BandJoinState(codeFailure: BandFailureReason.invalidInput);
      return;
    }
    state = BandJoinState(code: code);
    await confirmCode();
  }

  /// 밴드 시작의 "다음". 4자리 코드의 밴드를 찾아 확인 시트를 연다 (합류는 아직 안 한다).
  /// 없는 코드·이미 합류한 밴드·연결 실패면 시트를 열지 않고 입력칸 아래 안내로 보인다.
  /// 찾는 동안은 입력이 잠겨 응답이 다른 코드의 것이 되지 않는다.
  Future<void> confirmCode() async {
    if (!state.canConfirm) return;
    state = state.copyWith(previewing: true);
    BandPreview? band;
    BandFailureReason? failure;
    try {
      band = await ref.read(bandJoinRepositoryProvider).preview(state.code);
    } on BandFailure catch (error) {
      failure = error.reason;
    } on Exception catch (error) {
      if (kDebugMode) debugPrint('[Band] 코드로 밴드 찾기 실패: ${error.runtimeType}');
      failure = BandFailureReason.unknown;
    }
    _expireSessionIf(failure);
    if (!ref.mounted) return;
    state = state.copyWith(
      previewing: false,
      codeFailure: failure,
      band: band,
      confirming: band != null,
    );
  }

  /// 시트의 "다시 입력하기". 시트를 닫고 입력칸으로 돌아간다 (코드는 남겨 고칠 수 있게 한다).
  void cancelConfirm() {
    if (state.joining || state.joined != null) return;
    state = state.copyWith(confirming: false, band: null, joinFailure: null);
  }

  /// 시트의 "다음". 팀원으로 등록한다. 합류하는 중·합류한 뒤면 무시한다.
  /// 확인한 뒤에 밴드가 지워졌거나 다른 기기에서 먼저 합류했으면(없는 코드·이미 합류)
  /// 시트를 닫고 입력칸 아래 안내로 옮긴다.
  Future<void> join() async {
    if (!state.confirming || state.joining || state.joined != null) return;
    state = state.copyWith(joining: true, joinFailure: null);
    JoinedBand? joined;
    BandFailureReason? failure;
    try {
      joined = await ref.read(bandJoinRepositoryProvider).join(state.code);
    } on BandFailure catch (error) {
      failure = error.reason;
    } on Exception catch (error) {
      if (kDebugMode) debugPrint('[Band] 합류 실패: ${error.runtimeType}');
      failure = BandFailureReason.unknown;
    }
    _expireSessionIf(failure);
    if (!ref.mounted) return;
    if (failure
        case BandFailureReason.inviteNotFound ||
            BandFailureReason.alreadyMember) {
      state = state.copyWith(
        joining: false,
        confirming: false,
        band: null,
        codeFailure: failure,
      );
      return;
    }
    state = state.copyWith(
      joining: false,
      joinFailure: failure,
      joined: joined,
    );
  }

  /// 서버가 세션을 끝냈다: 세션 ViewModel이 듣고 토큰을 지운 뒤 로그인 화면으로.
  void _expireSessionIf(BandFailureReason? failure) {
    if (ref.mounted && failure == BandFailureReason.userNotFound) {
      ref.read(bandSessionExpiryProvider).notify('USER_005');
    }
  }
}
