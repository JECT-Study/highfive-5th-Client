import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip_group.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_progress_bar.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/keyboard_layout.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/band_draft.dart';
import '../../models/band_options.dart';
import '../../models/band_rules.dart';
import '../providers/band_providers.dart';
import '../view_models/band_create_view_model.dart';
import '../widgets/band_option_section.dart';

/// 온보딩 새 밴드 만들기 1: 밴드 이름·연주 장르·연주 기간
/// (Figma `온보딩-밴드정보 입력1`, node `2216:140161`). docs/api/band-create.md
///
/// 같은 이름의 밴드도 만들 수 있다. 이름의 형식과 길이는 앱에서 확인한다.
/// 칩은 서버 코드 목록(`GET /api/v1/codes`)으로 그린다. 색은 공통 토큰·위젯을 그대로 쓴다.
/// "다음"을 누르면 밴드 정보 2가 이 화면 위에 쌓인다.
class BandBasicsView extends ConsumerStatefulWidget {
  const BandBasicsView({
    super.key,
    required this.onBack,
    required this.onNext,
    this.showSteps = true,
  });

  /// 온보딩 단계 표시(N / 3 단계). 마이페이지 내 밴드 "+"로 열면 끈다.
  final bool showSteps;

  /// 밴드 시작(만들기·합류 고르기) 화면으로 돌아간다.
  final VoidCallback onBack;

  /// 이 화면을 다 채웠다. 라우터가 밴드 정보 2를 위에 쌓는다.
  final VoidCallback onNext;

  static const nameFieldKey = ValueKey('band_name');
  static const nameMessageKey = ValueKey('band_name_message');
  static const optionsRetryKey = ValueKey('band_basics_options_retry');
  static const genreCustomFieldKey = ValueKey('band_genre_custom');
  static const nextButtonKey = ValueKey('band_basics_next');

  @override
  ConsumerState<BandBasicsView> createState() => _BandBasicsViewState();
}

class _BandBasicsViewState extends ConsumerState<BandBasicsView> {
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
              if (widget.showSteps && !hasCompactKeyboardLayout(context)) ...[
                const SizedBox(height: AppSpacing.x5 + AppSpacing.x0_5),
                const ExcludeSemantics(
                  child: AppStepProgress(current: 2, total: 3, compact: true),
                ),
                const SizedBox(height: AppSpacing.x3_5),
                Text(
                  '3 / 3 단계',
                  style: textStyles.caption1Regular.copyWith(
                    color: colors.labelAlternative,
                  ),
                ),
              ],
              Expanded(
                // 행간을 지정하지 않은 Figma 폼 제목은 Pretendard 자체 행간을 쓴다.
                child: DefaultTextStyle.merge(
                  style: const TextStyle(height: kTextHeightNone),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(
                      top: AppSpacing.x8 + AppSpacing.x3,
                      bottom: AppSpacing.x6,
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
                        const SizedBox(height: AppSpacing.x2_5),
                        Text(
                          '밴드 활동에 필요한 기본 정보를 등록해 주세요.',
                          style: textStyles.body1Medium.copyWith(
                            color: colors.labelAlternative,
                          ),
                        ),
                        const SizedBox(
                          height:
                              AppSpacing.x8 + AppSpacing.x6 + AppSpacing.x0_5,
                        ),
                        AppFormSection(
                          title: '밴드 이름',
                          children: [
                            AppTextField(
                              key: BandBasicsView.nameFieldKey,
                              controller: _name,
                              hintText: '이름을 입력해 주세요.',
                              suffix: Text(
                                '${state.name.trim().length}/$bandNameMaxLength',
                                style: textStyles.caption1Regular.copyWith(
                                  color: colors.labelAlternative,
                                ),
                              ),
                              enabled: !state.locked,
                              invalid: state.nameProblem != null,
                              textInputAction: TextInputAction.done,
                              onChanged: viewModel.changeName,
                            ),
                            if (state.nameProblem case final problem?)
                              Text(
                                switch (problem) {
                                  BandNameProblem.invalidLength =>
                                    '밴드 이름은 1~$bandNameMaxLength자로 입력해 주세요',
                                  BandNameProblem.invalidCharacter =>
                                    '한글, 영문, 숫자, 공백만 쓸 수 있어요',
                                },
                                key: BandBasicsView.nameMessageKey,
                                style: textStyles.caption1Regular.copyWith(
                                  color: colors.statusDestructive,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.x8 + AppSpacing.x0_5),
                        ...switch (options) {
                          AsyncData(value: final options) => _optionSections(
                            state,
                            options,
                            viewModel,
                          ),
                          AsyncError() => [
                            BandOptionsError(
                              retryKey: BandBasicsView.optionsRetryKey,
                              onRetry: () =>
                                  ref.invalidate(bandOptionsProvider),
                            ),
                          ],
                          _ => [const LoadingView()],
                        },
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                spacing: AppSpacing.x2_5,
                children: [
                  Expanded(
                    child: AppButton(
                      label: '이전',
                      size: AppButtonSize.compactLarge,
                      variant: AppButtonVariant.weak,
                      onPressed: state.locked ? null : widget.onBack,
                    ),
                  ),
                  Expanded(
                    child: AppButton(
                      key: BandBasicsView.nextButtonKey,
                      label: '다음',
                      size: AppButtonSize.compactLarge,
                      onPressed: state.canProceedBasics ? widget.onNext : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.x0_5),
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
    return [
      BandOptionSection(
        title: '연주 장르',
        hint: '여러 개 선택할 수 있어요.',
        showRequired: false,
        options: [
          for (final option in options.genres)
            if (option.code == BandDraft.genreCustomCode)
              (code: option.code, label: '직접입력')
            else
              option,
        ],
        selectedCodes: state.genreCodes,
        onToggle: state.locked ? null : viewModel.toggleGenre,
        customSelected: state.genreCustomSelected,
        customValue: state.genreCustomName,
        customFieldKey: BandBasicsView.genreCustomFieldKey,
        customController: _genreCustomName,
        customHint: '장르를 입력해 주세요.',
        onCustomChanged: viewModel.changeGenreCustomName,
      ),
      const SizedBox(height: AppSpacing.x8 + AppSpacing.x1),
      AppFormSection(
        title: '연주 기간',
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
    ];
  }
}
