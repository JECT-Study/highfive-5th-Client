import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_progress_bar.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/keyboard_layout.dart';
import '../../../../shared/widgets/onboarding/onboarding_option_card.dart';
import '../../models/band_failure.dart';
import '../view_models/band_join_view_model.dart';
import '../widgets/band_invite_sheet.dart';
import '../widgets/band_joined_dialog.dart';

/// 온보딩 밴드 시작: 새 밴드 만들기 또는 코드로 합류하기
/// (Figma `온보딩-계정생성-새밴드만들기`, node `2216:140356`; 잘못된 코드 `2216:140335`).
///
/// 카드를 눌러 고른 뒤 "다음"으로 진행한다 (Figma 3216:62244, QA). 고르기 전에는 "다음"이 꺼져 있다 (PM).
/// "밴드 만들기"를 고르고 "다음"을 누르면 밴드 정보 1로 간다.
/// "코드로 합류하기"를 고르고 4자리를 넣은 뒤 "다음"을 누르면 코드의 밴드를 찾아 "이 밴드가 맞나요?" 시트를 연다
/// (기능명세서 5, docs/api/band-join.md).
class BandStartView extends ConsumerStatefulWidget {
  const BandStartView({
    super.key,
    required this.onCreate,
    required this.onJoined,
    required this.onOpenBand,
    required this.onBack,
    this.showSteps = true,
  });

  /// 온보딩 단계 표시(N / 3 단계). 마이페이지 내 밴드 "+"로 열면 끈다.
  final bool showSteps;

  /// 새 밴드 만들기. 라우터가 밴드 정보 1을 위에 쌓는다.
  final VoidCallback onCreate;

  /// 코드로 합류했고 완료 팝업을 "홈으로 가기"로 닫았다. 라우터가 홈으로 보낸다.
  final VoidCallback onJoined;

  /// 코드로 합류했고 완료 팝업에서 "밴드 프로필 보기"를 눌렀다. 라우터가 합류한 밴드의 프로필로 보낸다.
  final ValueChanged<int> onOpenBand;

  /// "이전": 저장한 개인 프로필을 고치러 간다. 라우터가 프로필 정보 화면을 위에 쌓는다.
  final VoidCallback onBack;

  static const createCardKey = ValueKey('band_start_create');
  static const codeCardKey = ValueKey('band_start_code_card');
  static const codeFieldKey = ValueKey('band_start_code');
  static const codeMessageKey = ValueKey('band_start_code_message');
  static const nextButtonKey = ValueKey('band_start_next');
  static const backButtonKey = ValueKey('band_start_back');

  /// 입력칸 아래 안내. 회원 없음은 세션이 끝나 라우터가 옮기므로 비운다.
  static String? _codeMessage(BandFailureReason reason) => switch (reason) {
    BandFailureReason.inviteNotFound => '존재하지 않는 코드예요. 다시 확인해 주세요.',
    // Figma에 시안이 없어 없는 코드와 같은 자리에 둔다 (docs/api/band-join.md "확인 필요").
    BandFailureReason.alreadyMember => '이미 합류한 밴드예요.',
    BandFailureReason.network => '네트워크 상태를 확인하고 다시 시도해 주세요.',
    BandFailureReason.userNotFound => null,
    // 사진 업로드 실패는 합류에서 오지 않는다.
    BandFailureReason.invalidInput ||
    BandFailureReason.photoRejected ||
    BandFailureReason.photoUploadFailed ||
    BandFailureReason.unknown => '잠시 후 다시 시도해 주세요.',
  };

  @override
  ConsumerState<BandStartView> createState() => _BandStartViewState();
}

/// 고른 시작 방법. 화면 안에서만 쓰는 선택이라 View가 갖는다.
enum _StartChoice { create, code }

class _BandStartViewState extends ConsumerState<BandStartView> {
  late final _code = TextEditingController(
    text: ref.read(bandJoinViewModelProvider).code,
  );

  /// 처음에는 아무것도 고르지 않는다. 이미 입력한 코드가 있으면(돌아온 경우) 코드로 합류하기를 골라 둔다.
  late _StartChoice? _choice = _code.text.isEmpty ? null : _StartChoice.code;

  void _choose(_StartChoice choice) {
    if (_choice == choice) return;
    setState(() => _choice = choice);
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  /// ViewModel이 대문자·4자리로 맞춘 값을 입력칸에 다시 보인다 (소문자·특수문자는 바로 바뀐다).
  void _changeCode(String value) {
    _choose(_StartChoice.code);
    ref.read(bandJoinViewModelProvider.notifier).changeCode(value);
    final code = ref.read(bandJoinViewModelProvider).code;
    if (_code.text == code) return;
    _code.value = TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
  }

  /// 4자리를 넣고 "다음"으로 밴드를 찾으면 확인 시트를 연다. 어떻게 닫히든(다시 입력하기·바깥 누르기·뒤로 가기)
  /// 입력칸으로 돌아간다. 합류해서 닫혔으면 완료 팝업을 띄우고, "홈으로 가기"로 닫히면
  /// [BandStartView.onJoined]를, "밴드 프로필 보기"면 [BandStartView.onOpenBand]를 부른다.
  /// Figma는 팝업을 홈 위에 그렸지만 홈(다른 기능)이 밴드 팝업을 열 수 없어 여기서 띄운다 (밴드 생성과 같다).
  Future<void> _openInviteSheet() async {
    final band = ref.read(bandJoinViewModelProvider).band;
    if (band == null) return;
    await showBandInviteSheet(context, band: band);
    if (!mounted) return;
    final joined = ref.read(bandJoinViewModelProvider).joined;
    if (joined == null) {
      ref.read(bandJoinViewModelProvider.notifier).cancelConfirm();
      return;
    }
    final openProfile = await showBandJoinedDialog(context, band: band);
    if (openProfile) {
      widget.onOpenBand(joined.id);
    } else {
      widget.onJoined();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(bandJoinViewModelProvider.select((s) => s.confirming), (
      wasOpen,
      isOpen,
    ) {
      if (wasOpen == false && isOpen) _openInviteSheet();
    });
    final state = ref.watch(bandJoinViewModelProvider);
    final viewModel = ref.read(bandJoinViewModelProvider.notifier);
    final colors = context.colors;
    final textStyles = context.textStyles;
    final codeMessage = switch (state.codeFailure) {
      final failure? => BandStartView._codeMessage(failure),
      null => null,
    };

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.showSteps && !hasCompactKeyboardLayout(context)) ...[
                const SizedBox(height: AppSpacing.x5),
                const AppStepProgress(current: 2, total: 3),
                Text(
                  '2 / 3 단계',
                  style: textStyles.caption1Regular.copyWith(
                    color: colors.labelAlternative,
                  ),
                ),
              ],
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.x8 + AppSpacing.x4,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.x5,
                    children: [
                      Text(
                        '밴드를 새로 만들거나,\n이미 생성된 밴드에 참여해보세요.',
                        style: textStyles.head.copyWith(
                          color: colors.labelNormal,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.x8 + AppSpacing.x6),
                      OnboardingOptionCard(
                        key: BandStartView.createCardKey,
                        title: '밴드 만들기',
                        description: '우리 팀 대표자라면 여기서 시작하세요.',
                        selected: _choice == _StartChoice.create,
                        onTap: state.locked
                            ? null
                            : () {
                                FocusScope.of(context).unfocus();
                                _choose(_StartChoice.create);
                              },
                      ),
                      OnboardingOptionCard(
                        key: BandStartView.codeCardKey,
                        title: '코드로 합류하기',
                        description: '대표자에게 받은 4자리 코드를 입력해요.',
                        type: OnboardingOptionType.code,
                        selected: _choice == _StartChoice.code,
                        onTap: state.locked
                            ? null
                            : () => _choose(_StartChoice.code),
                        // Figma: 입력칸과 안내 사이 4.
                        codeField: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: AppSpacing.x1,
                          children: [
                            AppTextField(
                              key: BandStartView.codeFieldKey,
                              controller: _code,
                              hintText: '4자리 코드를 입력해 주세요.',
                              // 찾는 중·시트를 연 동안은 고치지 못한다. 꺼진 모양으로 깜빡이지 않게 읽기 전용으로 둔다.
                              readOnly: state.locked,
                              // 서버가 코드를 거절했을 때만 빨간 테두리. 연결 실패는 문구만.
                              invalid:
                                  state.codeFailure ==
                                      BandFailureReason.inviteNotFound ||
                                  state.codeFailure ==
                                      BandFailureReason.alreadyMember,
                              keyboardType: TextInputType.visiblePassword,
                              onTap: () => _choose(_StartChoice.code),
                              textInputAction: TextInputAction.done,
                              onChanged: _changeCode,
                              onSubmitted: (_) => viewModel.confirmCode(),
                            ),
                            if (codeMessage != null)
                              Text(
                                codeMessage,
                                key: BandStartView.codeMessageKey,
                                style: textStyles.caption1SemiBold.copyWith(
                                  color: colors.labelAlternative,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.x2),
                child: Row(
                  spacing: AppSpacing.x2_5,
                  children: [
                    // 앞 단계(개인 프로필)는 저장되어 있어 고치는 화면으로 연다. 코드를 확인하는 동안은 막는다.
                    Expanded(
                      child: AppButton(
                        key: BandStartView.backButtonKey,
                        label: '이전',
                        variant: AppButtonVariant.weak,
                        onPressed: state.locked ? null : widget.onBack,
                      ),
                    ),
                    // 고르기 전에는 꺼져 있다. 밴드 만들기면 바로 켜진다. 코드로 합류하기면 4자리가 다 차야
                    // 켜지고, 밴드를 찾는 동안 로딩으로 보인다.
                    Expanded(
                      child: AppButton(
                        key: BandStartView.nextButtonKey,
                        label: '다음',
                        loading: state.previewing,
                        onPressed: switch (_choice) {
                          null => null,
                          _StartChoice.create =>
                            state.locked ? null : widget.onCreate,
                          _StartChoice.code =>
                            state.canConfirm ? viewModel.confirmCode : null,
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
