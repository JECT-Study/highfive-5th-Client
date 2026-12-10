import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_component_tokens.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Figma `TextArea` 여러 줄 입력창. [maxLength]가 있으면 입력칸 안 오른쪽 아래에 `글자 수/최대`를 보인다.
///
/// 기본은 높이가 정해진 칸(Figma 100)이고 넘치는 글은 칸 안에서 스크롤한다.
/// [minHeight]를 주면 그 높이부터 시작해 안내 문구·입력한 글에 맞춰 아래로 늘어난다
/// (글자 크기를 키운 기기에서도 넘치지 않는다).
class AppTextArea extends StatefulWidget {
  const AppTextArea({
    super.key,
    this.controller,
    this.hintText,
    this.enabled = true,
    this.maxLength,
    this.onChanged,
    this.minHeight,
  });

  final TextEditingController? controller;
  final String? hintText;
  final bool enabled;
  final int? maxLength;
  final ValueChanged<String>? onChanged;

  /// 늘어나는 칸의 처음 높이. null이면 높이가 정해진 칸([AppTextAreaTokens.height])이다.
  final double? minHeight;

  @override
  State<AppTextArea> createState() => _AppTextAreaState();
}

class _AppTextAreaState extends State<AppTextArea> {
  TextEditingController? _ownController;

  TextEditingController get _controller =>
      widget.controller ?? (_ownController ??= TextEditingController());

  @override
  void dispose() {
    _ownController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final enabled = widget.enabled;
    final maxLength = widget.maxLength;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTextAreaTokens.radius),
      borderSide: BorderSide(
        color: enabled ? colors.lineStrong : colors.interactionDisable,
      ),
    );
    final minHeight = widget.minHeight;
    final grows = minHeight != null;
    final counterStyle = textStyles.caption1Regular.copyWith(
      color: colors.labelAlternative,
    );
    // 글자 수 줄 높이만큼 아래 여백을 더 둔다. 늘어나는 칸은 기기 글자 크기에 맞춘 실제 줄 높이를 쓴다.
    final bottomPadding = switch ((maxLength, grows)) {
      (null, _) => AppTextAreaTokens.padding,
      (_, false) => AppTextAreaTokens.padding * 2,
      // 아래 여백 + 글자 수 한 줄 + 글과 글자 수 사이 간격.
      (_, true) =>
        AppTextAreaTokens.padding +
            MediaQuery.textScalerOf(context)
                .scale(counterStyle.fontSize! * (counterStyle.height ?? 1.2)) +
            AppSpacing.x1,
    };

    final field = TextField(
      controller: _controller,
      enabled: enabled,
      maxLength: maxLength,
      onChanged: widget.onChanged,
      // 입력칸 밖을 누르면 키보드를 내린다 ([AppTextField]와 같다).
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      expands: !grows,
      maxLines: null,
      textAlignVertical: TextAlignVertical.top,
      style: textStyles.body1Regular.copyWith(
        color: enabled ? colors.labelNormal : colors.labelAlternative,
      ),
      cursorColor: colors.labelNormal,
      buildCounter: (
        _, {
        required currentLength,
        required isFocused,
        maxLength,
      }) => null,
      decoration: InputDecoration(
        hintText: widget.hintText,
        hintStyle: textStyles.body1Regular.copyWith(
          color: colors.labelAlternative,
        ),
        filled: true,
        fillColor: enabled
            ? colors.backgroundNormal
            : colors.interactionDisable,
        contentPadding: EdgeInsets.fromLTRB(
          AppTextAreaTokens.padding,
          AppTextAreaTokens.padding,
          AppTextAreaTokens.padding,
          bottomPadding,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border,
        disabledBorder: border,
      ),
    );
    final counter = maxLength == null
        ? null
        : Positioned(
            right: AppTextAreaTokens.padding,
            bottom: AppTextAreaTokens.padding,
            child: ValueListenableBuilder(
              valueListenable: _controller,
              builder: (context, value, _) => Text(
                '${value.text.characters.length}/$maxLength',
                style: counterStyle,
              ),
            ),
          );

    if (grows) {
      // 칸이 입력창 크기를 따른다. passthrough로 최소 높이를 입력창에 그대로 넘긴다.
      return ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Stack(fit: StackFit.passthrough, children: [field, ?counter]),
      );
    }
    return SizedBox(
      height: AppTextAreaTokens.height,
      child: Stack(
        children: [
          Positioned.fill(child: field),
          ?counter,
        ],
      ),
    );
  }
}
