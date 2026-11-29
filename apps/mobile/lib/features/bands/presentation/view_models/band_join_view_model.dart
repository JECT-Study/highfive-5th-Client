import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../models/band_failure.dart';
import '../../models/band_invite.dart';
import '../../models/band_rules.dart';
import '../providers/band_providers.dart';

part 'band_join_view_model.freezed.dart';

/// 온보딩 밴드 시작의 "코드로 합류하기"와 "이 밴드가 맞나요?" 시트의 상태와 명령
/// (기능명세서 5, docs/api/band-join.md).
///
/// 코드 입력 → [BandJoinViewModel.findBand]로 밴드 조회 → 시트에서 [BandJoinViewModel.join].
/// 밴드 시작 화면이 닫히면 정리된다.
final bandJoinViewModelProvider =
    NotifierProvider.autoDispose<BandJoinViewModel, BandJoinState>(
      BandJoinViewModel.new,
    );

@freezed
abstract class BandJoinState with _$BandJoinState {
  const factory BandJoinState({
    /// 대문자·영문·숫자로 맞춘 입력 (최대 4자리).
    @Default('') String code,

    /// [code]로 밴드를 찾는 중. "다음"은 로딩으로 보이고 다시 눌리지 않는다.
    @Default(false) bool finding,

    /// 입력칸 아래 빨간 안내의 이유 (없는 코드·이미 합류·연결 실패…). 코드를 고치면 지운다.
    BandFailureReason? codeFailure,

    /// 찾은 밴드. 화면은 이 값이 생기면 확인 시트를 열고, 없어지면 닫는다.
    BandInvite? invite,

    /// 합류하는 중. 시트의 "다음"은 로딩으로 보이고 다시 눌리지 않는다.
    @Default(false) bool joining,

    /// 시트에서 합류가 실패한 이유 (연결 실패 등). 화면은 이 값이 생길 때 안내를 띄운다.
    /// 없는 코드·이미 합류는 시트를 닫고 [codeFailure]로 옮긴다.
    BandFailureReason? joinFailure,

    /// 합류한 밴드의 요약. 화면은 이 값이 생기면 홈으로 넘어가 합류 완료 팝업을 띄운다.
    BandInvite? joined,
  }) = _BandJoinState;

  const BandJoinState._();

  /// 밴드 시작의 "다음": 4자리가 다 찼고, 찾는 중·시트를 연 상태가 아니다.
  bool get canFind =>
      isCompleteInviteCode(code) &&
      !finding &&
      invite == null &&
      codeFailure == null;

  /// 입력을 바꿀 수 없다: 찾는 중이거나, 시트를 열었거나, 이미 합류했다.
  bool get locked => finding || invite != null || joined != null;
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

  /// 밴드 시작의 "다음". 4자리가 다 찼을 때만 서버에 묻는다.
  /// 없는 코드·이미 속한 밴드는 입력칸 아래 안내로, 찾으면 [BandJoinState.invite]에 담는다.
  Future<void> findBand() async {
    if (!state.canFind) return;
    final code = state.code;
    state = state.copyWith(finding: true, codeFailure: null);
    BandInvite? invite;
    BandFailureReason? failure;
    try {
      invite = await ref.read(bandJoinRepositoryProvider).findByCode(code);
    } on BandFailure catch (error) {
      failure = error.reason;
    } on Exception catch (error) {
      if (kDebugMode) debugPrint('[Band] 코드 조회 실패: $error');
      failure = BandFailureReason.unknown;
    }
    _expireSessionIf(failure);
    if (!ref.mounted) return;
    state = state.copyWith(
      finding: false,
      invite: invite,
      codeFailure: failure,
    );
  }

  /// 시트의 "다시 입력하기". 시트를 닫고 입력칸으로 돌아간다 (코드는 남겨 고칠 수 있게 한다).
  void dismissInvite() {
    if (state.joining || state.joined != null) return;
    state = state.copyWith(invite: null, joinFailure: null);
  }

  /// 시트의 "다음". 팀원으로 등록한다. 합류하는 중·합류한 뒤면 무시한다.
  /// 조회 뒤 코드가 사라졌거나 이미 합류했으면 시트를 닫고 입력칸 아래 안내로 옮긴다.
  Future<void> join() async {
    final invite = state.invite;
    if (invite == null || state.joining || state.joined != null) return;
    state = state.copyWith(joining: true, joinFailure: null);
    var joined = false;
    BandFailureReason? failure;
    try {
      await ref.read(bandJoinRepositoryProvider).join(state.code);
      joined = true;
    } on BandFailure catch (error) {
      failure = error.reason;
    } on Exception catch (error) {
      if (kDebugMode) debugPrint('[Band] 합류 실패: $error');
      failure = BandFailureReason.unknown;
    }
    _expireSessionIf(failure);
    if (!ref.mounted) return;
    if (failure
        case BandFailureReason.inviteNotFound ||
            BandFailureReason.alreadyMember) {
      state = state.copyWith(
        joining: false,
        invite: null,
        codeFailure: failure,
      );
      return;
    }
    state = state.copyWith(
      joining: false,
      joinFailure: failure,
      joined: joined ? invite : null,
    );
  }

  /// 서버가 세션을 끝냈다: 세션 ViewModel이 듣고 토큰을 지운 뒤 로그인 화면으로.
  void _expireSessionIf(BandFailureReason? failure) {
    if (failure == BandFailureReason.userNotFound) {
      ref.read(bandSessionExpiryProvider).notify('USER_005');
    }
  }
}
