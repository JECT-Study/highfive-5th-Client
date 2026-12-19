import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip_group.dart';
import '../../../../shared/widgets/app_dropdown.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_progress_bar.dart';
import '../../../../shared/widgets/app_text_area.dart';
import '../../../../shared/widgets/keyboard_layout.dart';
import '../../models/band_options.dart';
import '../../models/band_rules.dart';
import '../providers/band_providers.dart';
import '../view_models/band_create_view_model.dart';
import '../widgets/band_option_section.dart';
import '../widgets/region_picker_sheet.dart';

/// 온보딩 새 밴드 만들기 2: 연주 포지션·활동 지역·밴드 소개
/// (Figma `온보딩-밴드정보 입력2`, node `2216:139667`). docs/api/band-create.md
///
/// 활동할 시·도를 고르면 서버가 내려준 시·군·구 중 한 곳 이상을 선택한다.
/// 밴드 소개는 필수다.
/// 밴드 정보 1 위에 쌓이고, "다음"을 누르면 사진 화면이 이 위에 쌓인다.
class BandDetailsView extends ConsumerStatefulWidget {
  const BandDetailsView({
    super.key,
    required this.onBack,
    required this.onNext,
  });

  /// 밴드 정보 1로 돌아간다.
  final VoidCallback onBack;

  /// 이 화면을 다 채웠다. 라우터가 사진 화면을 위에 쌓는다.
  final VoidCallback onNext;

  static const optionsRetryKey = ValueKey('band_details_options_retry');
  static const positionCustomFieldKey = ValueKey('band_position_custom');
  static const regionDropdownKey = ValueKey('band_region');
  static const districtChipsKey = ValueKey('band_districts');
  static const districtRetryKey = ValueKey('band_districts_retry');
  static const introductionFieldKey = ValueKey('band_introduction');
  static const nextButtonKey = ValueKey('band_details_next');

  @override
  ConsumerState<BandDetailsView> createState() => _BandDetailsViewState();
}

class _BandDetailsViewState extends ConsumerState<BandDetailsView> {
  // 밴드 정보 1로 돌아갔다 다시 오면 이 화면은 새로 만들어진다. 입력은 상태에서 다시 채운다.
  late final _positionCustomName = TextEditingController(
    text: ref.read(bandCreateViewModelProvider).positionCustomName,
  );
  late final _introduction = TextEditingController(
    text: ref.read(bandCreateViewModelProvider).introduction,
  );

  @override
  void dispose() {
    _positionCustomName.dispose();
    _introduction.dispose();
    super.dispose();
  }

  Future<void> _pickRegion(BandOptions options, String? selectedCode) async {
    final code = await showRegionPickerSheet(
      context,
      regions: options.regions,
      selectedCode: selectedCode,
    );
    if (code == null || !mounted) return;
    await ref.read(bandCreateViewModelProvider.notifier).selectRegion(code);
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
              if (!hasCompactKeyboardLayout(context)) ...[
                const SizedBox(height: AppSpacing.x5),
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
                        '프로필을 완성해 주세요',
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
                      ...switch (options) {
                        AsyncData(value: final options) => [
                          BandOptionSection(
                            title: '연주 포지션',
                            hint: '우리 팀 포지션을 모두 선택해 주세요.',
                            options: options.positions,
                            selectedCodes: state.positionCodes,
                            onToggle: state.locked
                                ? null
                                : viewModel.togglePosition,
                            customSelected: state.positionCustomSelected,
                            customValue: state.positionCustomName,
                            customFieldKey:
                                BandDetailsView.positionCustomFieldKey,
                            customController: _positionCustomName,
                            customHint: '포지션을 입력해 주세요.',
                            onCustomChanged: viewModel.changePositionCustomName,
                          ),
                          const SizedBox(height: AppSpacing.x8),
                          AppFormSection(
                            title: '활동 지역',
                            required: true,
                            children: [
                              AppDropdown(
                                key: BandDetailsView.regionDropdownKey,
                                hintText: '지역을 선택해 주세요.',
                                value: _labelOf(
                                  options.regions,
                                  state.regionCode,
                                ),
                                onTap: state.locked
                                    ? null
                                    : () => _pickRegion(
                                        options,
                                        state.regionCode,
                                      ),
                              ),
                            ],
                          ),
                          if (state.regionCode != null) ...[
                            const SizedBox(height: AppSpacing.x8),
                            _districtSection(state, viewModel),
                          ],
                        ],
                        AsyncError() => [
                          BandOptionsError(
                            retryKey: BandDetailsView.optionsRetryKey,
                            onRetry: () => ref.invalidate(bandOptionsProvider),
                          ),
                        ],
                        _ => [
                          const Center(
                            child: CircularProgressIndicator.adaptive(),
                          ),
                        ],
                      },
                      const SizedBox(height: AppSpacing.x8),
                      AppFormSection(
                        title: '밴드 소개',
                        required: true,
                        children: [
                          AppTextArea(
                            key: BandDetailsView.introductionFieldKey,
                            controller: _introduction,
                            hintText: '우리 밴드를 소개해 주세요.',
                            enabled: !state.locked,
                            maxLength: introductionMaxLength,
                            onChanged: viewModel.changeIntroduction,
                          ),
                        ],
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
                    Expanded(
                      child: AppButton(
                        label: '이전',
                        variant: AppButtonVariant.weak,
                        onPressed: state.locked ? null : widget.onBack,
                      ),
                    ),
                    Expanded(
                      child: AppButton(
                        key: BandDetailsView.nextButtonKey,
                        label: '다음',
                        onPressed: state.canProceedDetails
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

  Widget _districtSection(
    BandCreateState state,
    BandCreateViewModel viewModel,
  ) {
    return AppFormSection(
      title: '시·군·구',
      required: true,
      hint: '활동할 곳을 모두 골라 주세요.',
      children: [
        switch (state.districtOptions) {
          AsyncData(value: final options) when options.isNotEmpty =>
            AppChipGroup(
              key: BandDetailsView.districtChipsKey,
              labels: [for (final option in options) option.label],
              selectedIndexes: {
                for (final (i, option) in options.indexed)
                  if (state.districtCodes.contains(option.code)) i,
              },
              onTap: state.locked
                  ? null
                  : (i) => viewModel.toggleDistrict(options[i].code),
            ),
          AsyncLoading() => const Center(
            child: CircularProgressIndicator.adaptive(),
          ),
          _ => BandOptionsError(
            retryKey: BandDetailsView.districtRetryKey,
            message: state.districtOptions.hasError
                ? '시·군·구 목록을 불러오지 못했어요.'
                : '선택할 수 있는 시·군·구가 없어요.',
            onRetry: viewModel.retryDistricts,
          ),
        },
      ],
    );
  }

  static String? _labelOf(List<BandOption> options, String? code) {
    for (final option in options) {
      if (option.code == code) return option.label;
    }
    return null;
  }
}
