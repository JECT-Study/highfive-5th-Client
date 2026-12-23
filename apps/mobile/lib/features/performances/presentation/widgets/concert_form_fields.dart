import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dropdown.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../../../shared/widgets/app_stepper.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_time_sheet.dart';

/// 공연 만들기와 공연 정보 수정이 함께 쓰는 입력칸 (Figma `공연정보수정` 2217:123929).

/// 제목 오른쪽에 "아직 미정이에요" 체크가 있는 FormSection (시간·장소·대관비).
/// 공통 `AppFormSection`에는 제목 옆 자리가 없어, 같은 글자 스타일·간격으로 머리줄만 따로 만든다.
class ConcertUndecidedSection extends StatelessWidget {
  const ConcertUndecidedSection({
    super.key,
    required this.title,
    required this.checkboxKey,
    required this.undecided,
    required this.onUndecided,
    required this.children,
  });

  final String title;
  final Key checkboxKey;
  final bool undecided;
  final ValueChanged<bool>? onUndecided;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final onUndecided = this.onUndecided;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: textStyles.title2SemiBold.copyWith(
                  color: colors.labelNormal,
                ),
              ),
            ),
            // 글자를 눌러도 체크가 바뀌게 한다. 읽는 이름은 체크박스에 둔다.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onUndecided == null ? null : () => onUndecided(!undecided),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppCheckbox(
                    key: checkboxKey,
                    checked: undecided,
                    onChanged: onUndecided,
                    semanticLabel: '$title 아직 미정이에요',
                  ),
                  ExcludeSemantics(
                    child: Text(
                      '아직 미정이에요',
                      style: textStyles.body1Regular.copyWith(
                        color: colors.labelAlternative,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        ...children,
      ],
    );
  }
}

/// 시작 ~ 종료 시간. [startTime]·[endTime]은 `HH:mm`이고 고르기 전이면 비어 있다.
class ConcertTimeFields extends StatelessWidget {
  const ConcertTimeFields({
    super.key,
    required this.startKey,
    required this.endKey,
    required this.startTime,
    required this.endTime,
    required this.invalid,
    required this.onPick,
  });

  final Key startKey;
  final Key endKey;
  final String startTime;
  final String endTime;
  final bool invalid;

  /// null이면 누를 수 없다 (미정이거나 저장 중).
  final void Function({required bool start})? onPick;

  @override
  Widget build(BuildContext context) {
    final onPick = this.onPick;
    Widget field({required bool start}) {
      final value = start ? startTime : endTime;
      return Expanded(
        child: AppDropdown(
          key: start ? startKey : endKey,
          filled: true,
          invalid: invalid,
          value: value.isEmpty ? null : value,
          hintText: start ? '시작' : '종료',
          onTap: onPick == null ? null : () => onPick(start: start),
        ),
      );
    }

    return Row(
      children: [
        field(start: true),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x1_5),
          child: Text(
            '~',
            style: context.textStyles.body1Regular.copyWith(
              color: context.colors.labelNormal,
            ),
          ),
        ),
        field(start: false),
      ],
    );
  }
}

/// 시작·종료 시간을 고르는 시트. 고른 값을 `HH:mm`으로, 닫으면 null을 돌려준다.
/// 종료 시간이 비어 있으면 시작 시간부터, 둘 다 비어 있으면 18:00부터 보인다.
Future<String?> pickConcertTime(
  BuildContext context, {
  required bool start,
  required String startTime,
  required String endTime,
}) async {
  final base = start || endTime.isEmpty ? startTime : endTime;
  final parsed = DateTime.tryParse('2000-01-01T$base');
  final picked = await showAppTimeSheet(
    context,
    title: start ? '공연 시작 시간' : '공연 종료 시간',
    initialTime: parsed == null
        ? const TimeOfDay(hour: 18, minute: 0)
        : TimeOfDay.fromDateTime(parsed),
  );
  return picked == null ? null : appTimeLabel(picked);
}

/// 지도 검색으로만 채우는 장소명과 주소.
class ConcertVenueFields extends StatelessWidget {
  const ConcertVenueFields({
    super.key,
    this.searchKey,
    required this.placeKey,
    required this.addressKey,
    required this.place,
    required this.address,
    required this.onSearch,
    this.showSearchButton = true,
    this.placeInvalid = false,
    this.addressInvalid = false,
    this.placeError,
    this.addressError,
  });

  final Key? searchKey;
  final Key placeKey;
  final Key addressKey;
  final TextEditingController place;
  final TextEditingController address;

  /// null이면 누를 수 없다.
  final VoidCallback? onSearch;
  final bool showSearchButton;
  final bool placeInvalid;
  final bool addressInvalid;
  final Widget? placeError;
  final Widget? addressError;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.x2,
    children: [
      if (showSearchButton)
        AppButton(
          key: searchKey,
          label: '지도에서 공연장 찾기',
          size: AppButtonSize.medium,
          variant: AppButtonVariant.weak,
          onPressed: onSearch,
        ),
      AppTextField(
        key: placeKey,
        controller: place,
        enabled: onSearch != null,
        readOnly: true,
        onTap: onSearch,
        invalid: placeInvalid,
        hintText: '공연 장소를 검색해 주세요',
      ),
      ?placeError,
      AppTextField(
        key: addressKey,
        controller: address,
        enabled: onSearch != null,
        readOnly: true,
        onTap: onSearch,
        invalid: addressInvalid,
        hintText: '장소를 선택하면 주소가 표시돼요',
      ),
      ?addressError,
    ],
  );
}

/// 전체 대관비. 입력 중에는 숫자 원문, 포커스를 잃으면 천 단위 쉼표를 보인다.
class ConcertRentalFeeField extends StatefulWidget {
  const ConcertRentalFeeField({
    super.key,
    required this.fieldKey,
    required this.initialValue,
    required this.enabled,
    required this.invalid,
    required this.onChanged,
  });

  final Key fieldKey;

  /// 쉼표 없는 숫자.
  final String initialValue;
  final bool enabled;
  final bool invalid;

  /// 쉼표를 뺀 숫자를 넘긴다. 소수점·부호가 섞이면 지우지 않고 적은 그대로 넘겨 검증에서 막는다.
  final ValueChanged<String> onChanged;

  @override
  State<ConcertRentalFeeField> createState() => _ConcertRentalFeeFieldState();
}

class _ConcertRentalFeeFieldState extends State<ConcertRentalFeeField> {
  static final _amount = RegExp(r'^(\d*|\d{1,3}(,\d{3})+)$');

  late final _controller = TextEditingController(
    text: formatConcertAmount(widget.initialValue),
  );
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_format);
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _format() {
    final text = _controller.text;
    if (!_amount.hasMatch(text)) return;
    final digits = text.replaceAll(',', '');
    final formatted = _focus.hasFocus ? digits : formatConcertAmount(digits);
    if (formatted == text) return;
    final cursor = _focus.hasFocus
        ? text
              .substring(
                0,
                _controller.selection.extentOffset.clamp(0, text.length),
              )
              .replaceAll(',', '')
              .length
        : formatted.length;
    _controller.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }

  void _change(String text) {
    if (!_amount.hasMatch(text)) {
      widget.onChanged(text);
      return;
    }
    final digits = text.replaceAll(',', '');
    final formatted = _focus.hasFocus ? digits : formatConcertAmount(digits);
    if (formatted != text) {
      _controller.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    widget.onChanged(digits);
  }

  @override
  Widget build(BuildContext context) => AppTextField(
    key: widget.fieldKey,
    controller: _controller,
    focusNode: _focus,
    enabled: widget.enabled,
    invalid: widget.invalid,
    hintText: '0',
    keyboardType: TextInputType.number,
    textInputAction: TextInputAction.done,
    suffix: Text(
      '원',
      style: context.textStyles.body1Regular.copyWith(
        color: context.colors.labelNormal,
      ),
    ),
    onChanged: _change,
  );
}

/// 천 단위 쉼표. 숫자만 있을 때 바꾼다.
String formatConcertAmount(String text) => RegExp(r'^\d+$').hasMatch(text)
    ? text.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',')
    : text;

/// 모집 팀 수. 버튼을 막을 때는 콜백을 null로 준다.
class ConcertTeamCountField extends StatelessWidget {
  const ConcertTeamCountField({
    super.key,
    this.stepperKey,
    required this.count,
    required this.description,
    required this.onDecrement,
    required this.onIncrement,
    this.error,
  });

  final Key? stepperKey;
  final int count;
  final String description;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;
  final Widget? error;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.x1,
                children: [
                  Text(
                    '모집 팀 수',
                    style: textStyles.title2SemiBold.copyWith(
                      color: colors.labelNormal,
                    ),
                  ),
                  Text(
                    description,
                    style: textStyles.caption1Regular.copyWith(
                      color: colors.labelAlternative,
                    ),
                  ),
                ],
              ),
            ),
            AppStepper(
              key: stepperKey,
              valueLabel: '$count팀',
              onDecrement: onDecrement,
              onIncrement: onIncrement,
            ),
          ],
        ),
        ?error,
      ],
    );
  }
}
