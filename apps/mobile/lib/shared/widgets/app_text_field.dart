import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_component_tokens.dart';
import '../theme/app_typography.dart';

/// 테두리 두께. Figma Input과 웹(border-box)처럼 여백 토큰은 이 테두리 안쪽에서 잰다.
const _borderWidth = 1.0;

/// 바깥 테두리에서 글자·아이콘까지 (Figma 654:5752 앞 아이콘 x=15).
const _inset = AppInputTokens.paddingX + _borderWidth;

/// Flutter M3 InputDecorator가 prefixIcon·suffixIcon과 입력 사이에 넣는 고정 간격
/// (`prefixToInputGap`·`inputToSuffixGap`, 설정 불가). Figma 간격(gap)에서 빼서 맞춘다.
const _materialIconGap = 4.0;

/// search는 V3 `2Fill`(`1701:13048`): 간격 8, 값 Body-1(M) label.strong.
/// 검색·지우기 아이콘과 동작은 기존 [AppTextField.prefix]·suffix로 넣는다.
enum AppTextFieldVariant { standard, search }

/// Figma `Input` 공통 입력창.
///
/// Figma Variant의 Weak(입력 전 안내 문구)와 Fill(입력한 값)은 입력 여부로 자동으로 바뀐다.
/// Disabled는 [enabled] = false, Error는 [invalid] = true.
/// 아이콘·단위가 필요하면 [prefix]·[suffix]에 넣는다 (Figma 검색 아이콘, `>`, 지우기 버튼, `원`·`장`).
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.hintText,
    this.subtext,
    this.variant = AppTextFieldVariant.standard,
    this.radius = AppInputTokens.radius,
    this.enabled = true,
    this.invalid = false,
    this.prefix,
    this.suffix,
    this.keyboardType,
    this.inputFormatters,
    this.textInputAction,
    this.obscureText = false,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.readOnly = false,
  }) : assert(subtext == null || variant == AppTextFieldVariant.standard);

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hintText;

  /// V3 `Fill/서브텍스트`(`1959:20282`): 테두리 안에서 입력값 아래에 놓는 보조행
  /// (최소 높이 56, 줄상자 17, Body-1(R) label.neutral).
  final String? subtext;
  final AppTextFieldVariant variant;
  final double radius;
  final bool enabled;

  /// 테두리를 오류 색으로 바꾼다. 오류 문구는 화면이 입력창 아래에 따로 둔다.
  final bool invalid;
  final Widget? prefix;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// 눌러서 다른 화면을 여는 입력창(Figma `next`)은 [readOnly] = true와 함께 쓴다.
  final VoidCallback? onTap;
  final bool readOnly;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  /// 보조문구형에서 호출자가 [AppTextField.focusNode]를 주지 않았을 때
  /// 상자 전체 탭 → 포커스 처리를 위해 만드는 노드.
  FocusNode? _internalFocusNode;

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_internalFocusNode ??= FocusNode());

  @override
  void dispose() {
    _internalFocusNode?.dispose();
    super.dispose();
  }

  /// 보조문구형은 테두리 여백·장식 영역을 눌러도 입력처럼 동작한다(A8 탭 영역 ≥ 44).
  /// 버튼 같은 상호작용 prefix·suffix는 제스처 경쟁에서 자손이 이기므로 탭을 뺏기지 않는다.
  void _handleBoxTap() {
    _effectiveFocusNode.requestFocus();
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final subtext = widget.subtext;
    final prefix = widget.prefix;
    final suffix = widget.suffix;
    final textStyle = switch (widget.variant) {
      AppTextFieldVariant.standard => textStyles.body1Regular,
      AppTextFieldVariant.search => textStyles.body1Medium,
    };
    // 보조행이 있으면 값·보조행이 Figma 줄상자 17에 들어가도록 행간을 좁힌다.
    final valueStyle = subtext == null
        ? textStyle
        : textStyle.copyWith(
            height: AppInputTokens.subtextLineHeight / textStyle.fontSize!,
          );
    final gap = switch (widget.variant) {
      AppTextFieldVariant.standard => AppInputTokens.gap,
      AppTextFieldVariant.search => AppInputTokens.searchGap,
    };
    final foreground = !widget.enabled
        ? colors.labelAlternative
        : widget.variant == AppTextFieldVariant.search
        ? colors.labelStrong
        : colors.labelNormal;

    // M3는 OutlineInputBorder.gapPadding(기본 4)을 입력 앞뒤 여백에도 더한다.
    // 떠 있는 라벨이 없으므로 0으로 두어 글자를 Figma처럼 테두리 안쪽 여백에 둔다.
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(widget.radius),
      borderSide: BorderSide(color: color, width: _borderWidth),
      gapPadding: 0,
    );

    // Figma에는 포커스 상태가 없어 기본 테두리와 같게 둔다.
    final normal = border(
      widget.invalid ? colors.statusDestructive : colors.controlBorder,
    );

    final field = TextField(
      controller: widget.controller,
      focusNode: subtext == null ? widget.focusNode : _effectiveFocusNode,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      onTap: widget.onTap,
      keyboardType: widget.keyboardType,
      inputFormatters: widget.inputFormatters,
      textInputAction: widget.textInputAction,
      obscureText: widget.obscureText,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      // 입력칸 밖을 누르면 키보드를 내린다 (Flutter 기본은 휴대폰 터치에서 내리지 않는다).
      // 다른 입력칸을 누르는 것은 밖으로 치지 않아 키보드가 깜빡이지 않는다.
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      textAlignVertical: TextAlignVertical.center,
      style: valueStyle.copyWith(color: foreground),
      cursorColor: colors.labelNormal,
      decoration: subtext != null
          // 보조행은 helperText로 테두리 안에 둔다. M3 subtextGap 4 = Figma 값·보조행 간격 4.
          ? InputDecoration(
              hintText: widget.hintText,
              hintStyle: valueStyle.copyWith(color: colors.labelAlternative),
              helperText: subtext,
              helperMaxLines: 1,
              helperStyle: valueStyle.copyWith(color: colors.labelNeutral),
              isDense: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
            )
          : InputDecoration(
              hintText: widget.hintText,
              hintStyle: textStyle.copyWith(color: colors.labelAlternative),
              filled: true,
              fillColor: widget.enabled
                  ? colors.raisedSurface
                  : colors.interactionDisable,
              constraints: const BoxConstraints.tightFor(
                height: AppInputTokens.height,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: _inset),
              prefixIcon: prefix == null
                  ? null
                  : Padding(
                      padding: EdgeInsets.only(
                        left: _inset,
                        right: gap - _materialIconGap,
                      ),
                      child: prefix,
                    ),
              prefixIconConstraints: const BoxConstraints(),
              suffixIcon: suffix == null
                  ? null
                  : Padding(
                      padding: EdgeInsets.only(
                        left: gap - _materialIconGap,
                        right: _inset,
                      ),
                      child: suffix,
                    ),
              suffixIconConstraints: const BoxConstraints(),
              border: normal,
              enabledBorder: normal,
              focusedBorder: normal,
              disabledBorder: border(colors.lineStrong),
            ),
    );

    if (subtext == null) return field;

    // helperText는 안쪽 입력칸의 보조행으로 배치하고 테두리는 두 행·아이콘 전체를 감싼다
    // (1959:20282 높이 56 = 테두리 1 + 위아래 8 + 줄상자 17×2 + 간격 4).
    // 56은 최소 높이: 글자 확대(textScaler)에서는 두 행이 잘리지 않게 상자가 늘어난다.
    // 상자 전체가 탭 영역이고(테두리 여백 포함), 시맨틱 탭은 입력창 노드가 맡으므로 여기서는 뺀다.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: widget.enabled ? _handleBoxTap : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppInputTokens.subtextHeight,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: widget.enabled
                ? colors.raisedSurface
                : colors.interactionDisable,
            border: Border.all(color: normal.borderSide.color),
            borderRadius: BorderRadius.circular(AppInputTokens.radius),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _inset),
            child: Row(
              spacing: gap,
              children: [
                ?prefix,
                // 보조행은 웹 aria-describedby처럼 입력창 노드에 합쳐 한 번만 읽히게 한다.
                Expanded(child: MergeSemantics(child: field)),
                ?suffix,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
