import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip_group.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_progress_bar.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/keyboard_layout.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/nickname_check_result.dart';
import '../../models/profile_failure.dart';
import '../../models/profile_options.dart';
import '../../models/profile_rules.dart';
import '../providers/profile_providers.dart';
import '../view_models/profile_view_model.dart';

/// 온보딩 개인 프로필 1단계: 닉네임·선호 장르·내 포지션
/// (Figma `온보딩-프로필정보 입력1`, node `2216:139626`). docs/api/profile.md
///
/// 닉네임 형식(글자·길이)은 입력이 멈추면 검사기가 보고, 중복 여부는 "중복 확인" 버튼으로 서버에 묻는다.
/// 장르·포지션 칩은 서버 코드 목록(`GET /api/v1/codes`)으로 그린다.
/// 색은 공통 토큰·위젯을 그대로 쓴다 (시안은 다크 팔레트, 앱은 아직 라이트 토큰만 있다).
/// "다음"을 누르면 사진 화면이 이 화면 위에 쌓이고, 저장은 사진 화면에서 한 번에 한다.
/// "이전"은 가입을 그만두는 것이다 (약관 동의는 이미 저장되어 되돌릴 화면이 없다).
/// 확인 팝업(Figma `2901:36007`)에서 "그만두기"를 골라야 그만둔다.
/// 밴드 시작에서 "이전"으로 돌아왔으면 저장된 프로필을 읽어 입력칸을 채운다.
///
/// 마이페이지 "수정하기"도 이 화면을 [editing]으로 연다 (수정 시안이 없어 온보딩 화면을 쓴다).
/// 단계 표시·인사 문구 대신 뒤로 가기가 있는 상단 바를 둔다. 상단 뒤로 가기·"이전"·시스템 뒤로 가기는
/// 저장된 값에서 바뀐 것이 없으면 바로, 있으면 "수정을 그만둘까요?"에서 "그만두기"를 골라야 [onLeave]로 닫는다.
class ProfileInfoView extends ConsumerStatefulWidget {
  const ProfileInfoView({
    super.key,
    required this.onNext,
    required this.onLeave,
    this.editing = false,
  });

  /// 정보를 다 채웠다. 라우터가 사진 화면을 위에 쌓는다.
  final VoidCallback onNext;

  /// 온보딩: 확인 팝업에서 "그만두기"를 골랐다. 라우터가 로그아웃하고 로그인 화면으로 보낸다.
  /// 수정([editing]): 닫는다 (바뀐 것이 있으면 확인 팝업 뒤). 라우터가 마이페이지로 닫는다.
  final VoidCallback onLeave;

  /// 마이페이지에서 저장된 프로필을 고친다. 가입 중이 아니다.
  final bool editing;

  static const nicknameFieldKey = ValueKey('profile_nickname');
  static const checkButtonKey = ValueKey('profile_check_nickname');
  static const nicknameMessageKey = ValueKey('profile_nickname_message');
  static const optionsRetryKey = ValueKey('profile_options_retry');
  static const genreCustomFieldKey = ValueKey('profile_genre_custom');
  static const positionCustomFieldKey = ValueKey('profile_position_custom');
  static const nextButtonKey = ValueKey('profile_next');
  static const leaveButtonKey = ValueKey('profile_leave');
  static const loadRetryKey = ValueKey('profile_load_retry');
  static const greetingKey = ValueKey('profile_greeting');
  static const topBackKey = ValueKey('profile_top_back');

  /// 서버 결과·입력 규칙별 안내 (docs/api/profile.md "화면 문구").
  static String _nicknameMessage(NicknameCheckResult result) =>
      switch (result) {
        NicknameCheckResult.available => '사용 가능한 닉네임 입니다.',
        NicknameCheckResult.invalidLength => '닉네임은 2~10자로 입력해 주세요',
        NicknameCheckResult.invalidCharacter => _forbiddenCharacterMessage,
        NicknameCheckResult.duplicated => '이미 사용 중인 이름이에요. 다른 이름을 입력해 주세요.',
        NicknameCheckResult.unavailable => '사용할 수 없는 닉네임이에요',
      };

  static const _forbiddenCharacterMessage = '한글, 영문, 숫자만 쓸 수 있어요';

  static String _failureMessage(ProfileFailureReason reason) =>
      reason == ProfileFailureReason.network
      ? '네트워크 상태를 확인해 주세요.'
      : '잠시 후 다시 시도해 주세요.';

  @override
  ConsumerState<ProfileInfoView> createState() => _ProfileInfoViewState();
}

class _ProfileInfoViewState extends ConsumerState<ProfileInfoView> {
  final _nickname = TextEditingController();
  final _genreCustomName = TextEditingController();
  final _positionCustomName = TextEditingController();

  /// 온보딩 "이전": 가입을 그만둘지 묻고, "그만두기"면 [ProfileInfoView.onLeave].
  /// 수정: 바뀐 것이 없으면 바로 닫고, 있으면 고친 것을 버릴지 묻는다.
  Future<void> _confirmLeave() async {
    if (widget.editing && !ref.read(profileViewModelProvider).hasChanges) {
      return widget.onLeave();
    }
    final leave = widget.editing
        ? await showAppDialog(
            context,
            title: '수정을 그만둘까요?',
            message: '고친 내용은 저장되지 않아요.',
            cancelLabel: '계속하기',
            confirmLabel: '그만두기',
          )
        : await showAppDialog(
            context,
            title: '가입을 그만둘까요?',
            cancelLabel: '계속하기',
            confirmLabel: '그만두기',
          );
    if (leave && mounted) widget.onLeave();
  }

  @override
  void dispose() {
    _nickname.dispose();
    _genreCustomName.dispose();
    _positionCustomName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileViewModelProvider);
    final nicknameStatus = _nicknameStatus(state);
    final options = ref.watch(profileOptionsProvider);
    final viewModel = ref.read(profileViewModelProvider.notifier);
    final colors = context.colors;
    final textStyles = context.textStyles;

    // 저장된 프로필을 읽었다: 입력칸(이 화면이 가진 컨트롤러)에 한 번 옮긴다.
    ref.listen(profileViewModelProvider.select((s) => s.loadingSaved), (
      previous,
      loading,
    ) {
      if (previous != true || loading) return;
      final loaded = ref.read(profileViewModelProvider);
      _nickname.text = loaded.nickname;
      _genreCustomName.text = loaded.genreCustomName;
      _positionCustomName.text = loaded.positionCustomName;
    });

    final compact = hasCompactKeyboardLayout(context);
    final scaffold = Scaffold(
      appBar: widget.editing && !compact
          ? AppTopBar(
              title: '프로필 수정',
              leading: AppIconButton(
                key: ProfileInfoView.topBackKey,
                icon: const AppIcon(AppIcons.arrowBack),
                tooltip: '뒤로',
                onPressed: state.saving ? null : _confirmLeave,
              ),
            )
          : null,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.editing && !compact) ...[
                const SizedBox(height: AppSpacing.x5),
                const AppStepProgress(current: 1, total: 3),
                Text(
                  '1 / 3 단계',
                  style: textStyles.caption1Regular.copyWith(
                    color: colors.labelAlternative,
                  ),
                ),
              ],
              Expanded(
                child: switch (state) {
                  ProfileState(loadingSaved: true) => const LoadingView(),
                  ProfileState(loadFailure: final failure?) => ErrorView(
                    message:
                        '프로필을 불러오지 못했어요. '
                        '${ProfileInfoView._failureMessage(failure)}',
                    actionLabel: '다시 시도',
                    actionKey: ProfileInfoView.loadRetryKey,
                    onAction: viewModel.retryLoad,
                  ),
                  _ => SingleChildScrollView(
                    // 수정은 단계 표시·인사 문구 없이 닉네임부터 보인다.
                    padding: EdgeInsets.only(
                      top: widget.editing
                          ? AppSpacing.x5
                          : AppSpacing.x8 + AppSpacing.x4,
                      bottom: AppSpacing.x8 + AppSpacing.x4,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!widget.editing) ...[
                          Text(
                            '반가워요,\n나를 소개해 주세요!',
                            key: ProfileInfoView.greetingKey,
                            style: textStyles.head.copyWith(
                              color: colors.labelNormal,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.x3),
                          Text(
                            '밴드 활동에 필요한 프로필 정보를 입력해 주세요.',
                            style: textStyles.body1Medium.copyWith(
                              color: colors.labelAlternative,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.x8 + AppSpacing.x6),
                        ],
                        // Figma 3216:61622·61663: 확인 결과는 제목 옆 힌트 자리에 바꿔 보인다.
                        AppFormSection(
                          title: '닉네임',
                          required: true,
                          hint: nicknameStatus?.message ?? '2~10자로 설정해주세요.',
                          hintColor: nicknameStatus?.color,
                          hintKey: nicknameStatus == null
                              ? null
                              : ProfileInfoView.nicknameMessageKey,
                          children: [
                            AppTextField(
                              key: ProfileInfoView.nicknameFieldKey,
                              controller: _nickname,
                              hintText: '이름을 입력해 주세요.',
                              enabled: !state.saving,
                              invalid:
                                  state.nicknameCheck != null &&
                                  !state.nicknameAvailable,
                              textInputAction: TextInputAction.done,
                              onChanged: viewModel.changeNickname,
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: AppButton(
                                key: ProfileInfoView.checkButtonKey,
                                label: '중복 확인',
                                variant: AppButtonVariant.weak,
                                size: AppButtonSize.small,
                                loading: state.checkingNickname,
                                onPressed: state.canCheckNickname
                                    ? viewModel.checkNickname
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.x8),
                        ...switch (options) {
                          AsyncData(value: final options) => [
                            _OptionSection(
                              title: '선호 장르',
                              hint: '여러 개 선택할 수 있어요.',
                              options: options.genres,
                              selectedCodes: state.genreCodes,
                              onToggle: state.saving
                                  ? null
                                  : viewModel.toggleGenre,
                              customSelected: state.genreCustomSelected,
                              customValue: state.genreCustomName,
                              customFieldKey:
                                  ProfileInfoView.genreCustomFieldKey,
                              customController: _genreCustomName,
                              customHint: '장르를 입력해 주세요.',
                              onCustomChanged: viewModel.changeGenreCustomName,
                            ),
                            const SizedBox(height: AppSpacing.x8),
                            _OptionSection(
                              title: '내 포지션',
                              hint: '내 포지션을 모두 선택해 주세요.',
                              options: options.positions,
                              selectedCodes: state.positionCodes,
                              onToggle: state.saving
                                  ? null
                                  : viewModel.togglePosition,
                              customSelected: state.positionCustomSelected,
                              customValue: state.positionCustomName,
                              customFieldKey:
                                  ProfileInfoView.positionCustomFieldKey,
                              customController: _positionCustomName,
                              customHint: '포지션을 입력해 주세요.',
                              onCustomChanged:
                                  viewModel.changePositionCustomName,
                            ),
                          ],
                          AsyncError() => [
                            _OptionsError(
                              onRetry: () =>
                                  ref.invalidate(profileOptionsProvider),
                            ),
                          ],
                          _ => [const LoadingView()],
                        },
                      ],
                    ),
                  ),
                },
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.x2),
                child: Row(
                  spacing: AppSpacing.x2_5,
                  children: [
                    // 온보딩은 그만둘지 물은 뒤 로그인 화면으로. 수정은 상단 뒤로 가기와 같다.
                    Expanded(
                      child: AppButton(
                        key: ProfileInfoView.leaveButtonKey,
                        label: '이전',
                        variant: AppButtonVariant.weak,
                        onPressed: state.saving ? null : _confirmLeave,
                      ),
                    ),
                    Expanded(
                      child: AppButton(
                        key: ProfileInfoView.nextButtonKey,
                        label: '다음',
                        onPressed: state.canProceed ? widget.onNext : null,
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
    if (!widget.editing) return scaffold;
    // 수정: 시스템 뒤로 가기도 상단 뒤로 가기와 같다. 바뀐 것이 있으면 막고 묻는다.
    return PopScope(
      canPop: !state.hasChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !state.saving) _confirmLeave();
      },
      child: scaffold,
    );
  }

  /// 닉네임 힌트 자리에 보일 확인 결과: 중복 확인 실패 → 형식 검사·중복 확인 결과.
  /// 결과가 없으면 null (기본 힌트를 보인다). 사용 가능은 기본 힌트 색, 그 밖은 오류 색이다.
  ({String message, Color? color})? _nicknameStatus(ProfileState state) {
    final colors = context.colors;
    if (state.nicknameCheckFailure case final failure?) {
      return (
        message: '닉네임을 확인하지 못했어요. ${ProfileInfoView._failureMessage(failure)}',
        color: colors.statusDestructive,
      );
    }
    if (state.nicknameCheck case final result?) {
      return (
        message: ProfileInfoView._nicknameMessage(result),
        color: state.nicknameAvailable ? null : colors.statusDestructive,
      );
    }
    return null;
  }
}

/// 장르·포지션 선택지를 받지 못했다. 다시 받을 수 있게 한다.
class _OptionsError extends StatelessWidget {
  const _OptionsError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: AppSpacing.x3,
      children: [
        Text(
          '장르·포지션 목록을 불러오지 못했어요.',
          style: context.textStyles.body1Medium.copyWith(
            color: context.colors.labelAlternative,
          ),
        ),
        AppButton(
          key: ProfileInfoView.optionsRetryKey,
          label: '다시 시도',
          variant: AppButtonVariant.weak,
          size: AppButtonSize.small,
          onPressed: onRetry,
        ),
      ],
    );
  }
}

/// 장르·포지션 항목: 칩 묶음과, "직접입력"을 고르면 나오는 입력칸.
class _OptionSection extends StatelessWidget {
  const _OptionSection({
    required this.title,
    required this.hint,
    required this.options,
    required this.selectedCodes,
    required this.onToggle,
    required this.customSelected,
    required this.customValue,
    required this.customFieldKey,
    required this.customController,
    required this.customHint,
    required this.onCustomChanged,
  });

  final String title;
  final String hint;
  final List<ProfileOption> options;
  final List<String> selectedCodes;
  final ValueChanged<String>? onToggle;
  final bool customSelected;
  final String customValue;
  final Key customFieldKey;
  final TextEditingController customController;
  final String customHint;
  final ValueChanged<String> onCustomChanged;

  /// 직접입력 값이 규칙에 어긋나면 안내. 비어 있으면 "다음"만 막고 안내는 하지 않는다.
  String? get _customMessage {
    final value = customValue.trim();
    if (value.isEmpty || isValidCustomName(value)) return null;
    return value.length > customNameMaxLength
        ? '$customNameMaxLength자까지 쓸 수 있어요'
        : ProfileInfoView._forbiddenCharacterMessage;
  }

  @override
  Widget build(BuildContext context) {
    final onToggle = this.onToggle;
    final customMessage = customSelected ? _customMessage : null;
    return AppFormSection(
      title: title,
      required: true,
      hint: hint,
      children: [
        AppChipGroup(
          labels: [for (final option in options) option.label],
          selectedIndexes: {
            for (final (i, option) in options.indexed)
              if (selectedCodes.contains(option.code)) i,
          },
          onTap: onToggle == null ? null : (i) => onToggle(options[i].code),
        ),
        if (customSelected)
          AppTextField(
            key: customFieldKey,
            controller: customController,
            hintText: customHint,
            suffix: Text(
              '${customValue.trim().length}/$customNameMaxLength',
              style: context.textStyles.caption1Regular.copyWith(
                color: context.colors.labelAlternative,
              ),
            ),
            invalid: customMessage != null,
            textInputAction: TextInputAction.done,
            onChanged: onCustomChanged,
          ),
        if (customMessage != null)
          Text(
            customMessage,
            style: context.textStyles.caption1Regular.copyWith(
              color: context.colors.statusDestructive,
            ),
          ),
      ],
    );
  }
}
