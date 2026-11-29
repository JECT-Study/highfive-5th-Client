import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip_group.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_progress_bar.dart';
import '../../../../shared/widgets/app_stepper.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../models/band_failure.dart';
import '../../models/band_name_check_result.dart';
import '../../models/band_options.dart';
import '../providers/band_providers.dart';
import '../view_models/band_create_view_model.dart';
import '../widgets/band_option_section.dart';

/// 온보딩 새 밴드 만들기 1: 밴드 이름·연주 장르·연주 기간·팀원 수
/// (Figma `온보딩-밴드정보 입력1`, node `2216:140161`). docs/api/band-create.md
///
/// 이름 형식(글자·길이)은 입력이 멈추면 검사기가 보고, 중복 여부는 "중복 확인" 버튼으로 서버에 묻는다.
/// 칩은 서버 코드 목록(`GET /api/v1/codes`)으로 그린다. 색은 공통 토큰·위젯을 그대로 쓴다.
/// "다음"을 누르면 밴드 정보 2가 이 화면 위에 쌓인다.
class BandBasicsView extends ConsumerStatefulWidget {
  const BandBasicsView({
    super.key,
    required this.onBack,
    required this.onNext,
    this.showSteps = true,
  });

  /// 밴드 시작(만들기·합류 고르기) 화면으로 돌아간다.
  final VoidCallback onBack;

  /// 이 화면을 다 채웠다. 라우터가 밴드 정보 2를 위에 쌓는다.
  final VoidCallback onNext;

  /// 온보딩 단계 표시(진행 막대·"n / 3 단계"). 마이페이지에서 열면 false다.
  final bool showSteps;

  static const nameFieldKey = ValueKey('band_name');
  static const checkButtonKey = ValueKey('band_check_name');
  static const nameMessageKey = ValueKey('band_name_message');
  static const optionsRetryKey = ValueKey('band_basics_options_retry');
  static const genreCustomFieldKey = ValueKey('band_genre_custom');
  static const nextButtonKey = ValueKey('band_basics_next');

  /// 서버 결과·입력 규칙별 안내. 기능명세서에 문구가 없어 닉네임 문구에 맞췄다.
  static String _nameMessage(BandNameCheckResult result) => switch (result) {
    BandNameCheckResult.available => '사용 가능한 밴드 이름입니다',
    BandNameCheckResult.invalidLength => '밴드 이름은 1~10자로 입력해 주세요',
    BandNameCheckResult.invalidCharacter => forbiddenCharacterMessage,
    BandNameCheckResult.duplicated => '이미 사용 중인 밴드 이름이에요',
    BandNameCheckResult.unavailable => '사용할 수 없는 밴드 이름이에요',
  };

  static String _failureMessage(BandFailureReason reason) =>
      reason == BandFailureReason.network
      ? '네트워크 상태를 확인해 주세요.'
      : '잠시 후 다시 시도해 주세요.';

  @override
  ConsumerState<BandBasicsView> createState() => _BandBasicsViewState();
}

class _BandBasicsViewState extends ConsumerState<BandBasicsView> {
  // 이름이 겹쳐 사진 화면에서 돌아오면 다시 만들어질 수 있다. 입력은 상태에서 다시 채운다.
  late final _name = TextEditingController(
    text: ref.read(bandCreateViewModelProvider).name,
  );
  late final _genreCustomName = TextEditingController(
    text: ref.read(bandCreateViewModelProvider).genreCustomName,
  );

  @override
  void dispose() {
    _name.dispose();
    _genreCustomName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bandCreateViewModelProvider);
    final options = ref.watch(bandOptionsProvider);
    final viewModel = ref.read(bandCreateViewModelProvider.notifier);
    final colors = context.colors;
    final textStyles = context.textStyles;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.x5),
              if (widget.showSteps) ...[
                const AppStepProgress(current: 3, total: 3),
                Text(
                  '3 / 3 단계',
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
                    children: [
                      Text(
                        '우리 밴드를 소개해 주세요!',
                        style: textStyles.head.copyWith(
                          color: colors.labelNormal,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.x3),
                      Text(
                        '밴드 활동에 필요한 기본 정보를 등록해 주세요.',
                        style: textStyles.body1Medium.copyWith(
                          color: colors.labelAlternative,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.x8 + AppSpacing.x6),
                      AppFormSection(
                        title: '밴드 이름',
                        required: true,
                        children: [
                          AppTextField(
                            key: BandBasicsView.nameFieldKey,
                            controller: _name,
                            hintText: '이름을 입력해 주세요.',
                            enabled: !state.locked,
                            invalid:
                                state.nameCheck != null && !state.nameAvailable,
                            textInputAction: TextInputAction.done,
                            onChanged: viewModel.changeName,
                          ),
                          ?_nameStatus(state),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: AppButton(
                              key: BandBasicsView.checkButtonKey,
                              label: '중복 확인',
                              variant: AppButtonVariant.weak,
                              size: AppButtonSize.small,
                              loading: state.checkingName,
                              onPressed: state.canCheckName
                                  ? viewModel.checkName
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.x8),
                      ...switch (options) {
                        AsyncData(value: final options) => _optionSections(
                          state,
                          options,
                          viewModel,
                        ),
                        AsyncError() => [
                          BandOptionsError(
                            retryKey: BandBasicsView.optionsRetryKey,
                            onRetry: () => ref.invalidate(bandOptionsProvider),
                          ),
                        ],
                        _ => [
                          const Center(
                            child: CircularProgressIndicator.adaptive(),
                          ),
                        ],
                      },
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.x2),
                child: Row(
                  spacing: AppSpacing.x2_5,
                  children: [
                    Expanded(
                      child: AppButton(
                        label: '이전',
                        variant: AppButtonVariant.weak,
                        onPressed: state.locked ? null : widget.onBack,
                      ),
                    ),
                    Expanded(
                      child: AppButton(
                        key: BandBasicsView.nextButtonKey,
                        label: '다음',
                        onPressed: state.canProceedBasics
                            ? widget.onNext
                            : null,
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

  List<Widget> _optionSections(
    BandCreateState state,
    BandOptions options,
    BandCreateViewModel viewModel,
  ) {
    final colors = context.colors;
    return [
      BandOptionSection(
        title: '연주 장르',
        hint: '여러개 선택할 수 있어요.',
        options: options.genres,
        selectedCodes: state.genreCodes,
        onToggle: state.locked ? null : viewModel.toggleGenre,
        customSelected: state.genreCustomSelected,
        customValue: state.genreCustomName,
        customFieldKey: BandBasicsView.genreCustomFieldKey,
        customController: _genreCustomName,
        customHint: '장르를 입력해 주세요.',
        onCustomChanged: viewModel.changeGenreCustomName,
      ),
      const SizedBox(height: AppSpacing.x8),
      AppFormSection(
        title: '연주 기간',
        required: true,
        children: [
          AppChipGroup(
            labels: [for (final option in options.careerLevels) option.label],
            selectedIndexes: {
              for (final (i, option) in options.careerLevels.indexed)
                if (option.code == state.careerLevel) i,
            },
            onTap: state.locked
                ? null
                : (i) =>
                      viewModel.selectCareerLevel(options.careerLevels[i].code),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.x8),
      Row(
        children: [
          Expanded(
            child: Text(
              '팀원 수 *',
              style: context.textStyles.title2SemiBold.copyWith(
                color: colors.labelNormal,
              ),
            ),
          ),
          AppStepper(
            valueLabel: '${state.memberCount}',
            onDecrement: state.locked || !state.canDecreaseMemberCount
                ? null
                : viewModel.decreaseMemberCount,
            onIncrement: state.locked || !state.canIncreaseMemberCount
                ? null
                : viewModel.increaseMemberCount,
          ),
        ],
      ),
    ];
  }

  /// 이름 아래 한 줄: 중복 확인 실패 → 형식 검사·중복 확인 결과.
  /// 아무것도 없으면 null (줄을 비운다).
  Widget? _nameStatus(BandCreateState state) {
    final colors = context.colors;
    final style = context.textStyles.caption1Regular;
    Text line(String message, Color color) => Text(
      message,
      key: BandBasicsView.nameMessageKey,
      style: style.copyWith(color: color),
    );

    if (state.nameCheckFailure case final failure?) {
      return line(
        '밴드 이름을 확인하지 못했어요. ${BandBasicsView._failureMessage(failure)}',
        colors.statusDestructive,
      );
    }
    if (state.nameCheck case final result?) {
      return line(
        BandBasicsView._nameMessage(result),
        state.nameAvailable ? colors.statusPositive : colors.statusDestructive,
      );
    }
    return null;
  }
}
