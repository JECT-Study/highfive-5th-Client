import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip_group.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../models/band_options.dart';
import '../../models/band_rules.dart';

/// 글자 규칙 안내 (닉네임과 같은 문구).
const forbiddenCharacterMessage = '한글, 영문, 숫자만 쓸 수 있어요';

/// 장르·포지션 항목: 여러 개 고르는 칩 묶음과, "직접입력"을 고르면 나오는 입력칸.
class BandOptionSection extends StatelessWidget {
  const BandOptionSection({
    super.key,
    required this.title,
    required this.hint,
    this.showRequired = true,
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
  final bool showRequired;
  final List<BandOption> options;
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
        : forbiddenCharacterMessage;
  }

  @override
  Widget build(BuildContext context) {
    final onToggle = this.onToggle;
    final customMessage = customSelected ? _customMessage : null;
    return AppFormSection(
      title: title,
      required: showRequired,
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

/// 선택지를 받지 못했다. 다시 받을 수 있게 한다. 밴드 정보 1·2가 같이 쓴다.
class BandOptionsError extends StatelessWidget {
  const BandOptionsError({
    super.key,
    required this.retryKey,
    required this.onRetry,
    this.message = '선택 목록을 불러오지 못했어요.',
  });

  final Key retryKey;
  final VoidCallback onRetry;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: AppSpacing.x3,
      children: [
        Text(
          message,
          style: context.textStyles.body1Medium.copyWith(
            color: context.colors.labelAlternative,
          ),
        ),
        AppButton(
          key: retryKey,
          label: '다시 시도',
          variant: AppButtonVariant.weak,
          size: AppButtonSize.small,
          onPressed: onRetry,
        ),
      ],
    );
  }
}
