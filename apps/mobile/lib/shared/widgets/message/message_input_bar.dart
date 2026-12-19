import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_component_tokens.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../app_button.dart';
import '../app_icon.dart';
import '../app_top_bar.dart';

/// Figma `MessageInput` (메시지). 채팅방 아래 둥근 메시지 입력창과 보내기 버튼.
///
/// Figma 입력전·입력후는 [controller]에 글자가 있는지로 저절로 바뀐다.
/// 버튼과 키보드는 공백이 아닌 글자가 있을 때 같은 [onSend]를 부른다.
/// [sending]이면 두 경로를 모두 막고, 전송 성공 후 입력창 비우기는 쓰는 쪽이 한다.
/// 공통 `AppTextField`는 모서리가 10으로 고정이라, Figma의 양끝 둥근 입력창을 입력창 토큰으로 직접 그린다.
class MessageInputBar extends StatelessWidget {
  const MessageInputBar({
    super.key,
    required this.controller,
    required this.hintText,
    required this.sendLabel,
    required this.onSend,
    this.enabled = true,
    this.sending = false,
    this.disabledIndicator,
    this.concert = false,
    this.invalid = false,
  });

  final TextEditingController controller;
  final String hintText;

  /// 보내기 버튼 이름. 화면 읽기 프로그램이 읽고, 길게 누르면 보인다 (예: 보내기).
  final String sendLabel;
  final VoidCallback? onSend;

  /// false면 글자를 넣을 수 없다 (예: 팀 대표가 아닌 팀원).
  final bool enabled;

  /// 전송 결과를 기다리는 동안 입력과 재전송을 막고 버튼 자리에 진행 상태를 보여 준다.
  final bool sending;
  final bool concert;

  /// 보낸 글이 거절됐다 (예: 사용할 수 없는 단어). 테두리를 빨갛게 한다. 글을 고치면 쓰는 쪽이 끈다.
  final bool invalid;

  /// 비활성 상태에서 전송 버튼 대신 보여 줄 표시. 동작은 포함하지 않는다.
  final Widget? disabledIndicator;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final editable = enabled && !sending;
    final textStyle = context.textStyles.body1Regular;
    return Container(
      height: AppInputTokens.height,
      padding: concert
          ? const EdgeInsets.only(left: AppSpacing.x4, right: AppSpacing.x1_5)
          : const EdgeInsets.symmetric(horizontal: AppInputTokens.paddingX),
      decoration: BoxDecoration(
        color: colors.inputSurface,
        border: Border.all(
          color: invalid ? colors.statusDestructive : colors.inputBorder,
        ),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        spacing: AppInputTokens.gap,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              enabled: editable,
              textInputAction: TextInputAction.send,
              onSubmitted: (text) {
                if (editable && text.trim().isNotEmpty) onSend?.call();
              },
              style: textStyle.copyWith(color: colors.labelNormal),
              cursorColor: colors.labelNormal,
              decoration: InputDecoration.collapsed(
                hintText: hintText,
                hintStyle: textStyle.copyWith(color: colors.inputPlaceholder),
              ),
            ),
          ),
          if (!enabled && disabledIndicator != null)
            disabledIndicator!
          else if (sending)
            Semantics(
              label: '메시지 전송 중',
              liveRegion: true,
              child: SizedBox.square(
                dimension: AppTopBarTokens.iconButtonSize,
                child: Center(
                  child: AppButtonLoadingDots(color: colors.iconNormal),
                ),
              ),
            )
          else
            SizedBox(
              width: concert ? AppTopBarTokens.iconButtonSize : null,
              height: concert ? AppTopBarTokens.iconButtonSize : null,
              child: ValueListenableBuilder(
                valueListenable: controller,
                builder: (context, value, _) => AppIconButton(
                  icon: AppIcon(AppIcons.sendFill, color: colors.iconNormal),
                  tooltip: sendLabel,
                  onPressed: editable && value.text.trim().isNotEmpty
                      ? onSend
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
