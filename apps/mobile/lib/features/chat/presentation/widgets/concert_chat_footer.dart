import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/message/message_input_bar.dart';

/// 권한은 저장소가 계산하고 화면은 그 결과만 표시한다.
/// Figma 2216:138342 / 2216:138380: 팀원에게는 읽기 전용 안내를 표시한다.
class ConcertChatFooter extends StatelessWidget {
  // 좁은 화면에서 두 줄로 접히는 안내와 입력창 위에 토스트를 띄운다.
  static const _guidanceGap = AppSpacing.x7_5;
  static const heightWithNotice =
      AppInputTokens.height +
      AppInputTokens.concertComposerBottomPadding +
      _guidanceGap +
      AppNoticeTokens.paddingY * 2 +
      AppFontSize.body1 * AppLineHeight.body1 * 2;

  const ConcertChatFooter({
    super.key,
    required this.canSend,
    required this.controller,
    required this.onSend,
    this.controls = const [],
    this.compact = false,
    this.invalid = false,
  });

  final bool canSend;
  final TextEditingController controller;
  final VoidCallback? onSend;
  final List<Widget> controls;
  final bool compact;

  /// 보낸 글이 거절돼 입력창을 오류로 표시한다 ([MessageInputBar.invalid]).
  final bool invalid;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 키보드 때문에 한 줄의 대화도 읽기 어려우면 일반 안내만 잠시 접는다.
        if (!compact || !canSend || controls.isNotEmpty)
          Flexible(
            child: SafeArea(
              top: false,
              bottom: !canSend,
              child: SingleChildScrollView(
                key: const ValueKey('concert_chat_controls'),
                primary: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...controls,
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.x5,
                        0,
                        AppSpacing.x5,
                        canSend ? _guidanceGap : AppSpacing.x4,
                      ),
                      child: AppNotice(
                        key: canSend
                            ? null
                            : const ValueKey('concert_chat_read_only'),
                        message: canSend
                            ? '확정된 내용은 정보, 피드, 일정 탭에 기록해 주세요.'
                            : '대표자만 메시지를 보낼 수 있어요.\n하고 싶은 말은 우리 팀 대표자에게 전해주세요.',
                        icon: AppIcon(
                          canSend ? AppIcons.infoFilled : AppIcons.lock,
                        ),
                        backgroundColor: colors.fillStrong,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        // 입력창의 배경은 화면 끝까지 이어지고 입력·전송 영역만 시스템 UI를 피한다.
        if (canSend)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: Theme.of(context).brightness == Brightness.dark
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        colors.staticBlack.withValues(alpha: 0),
                        colors.staticBlack.withValues(alpha: .8),
                      ],
                      stops: const [0, .8835],
                    )
                  : null,
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.x5,
                  0,
                  AppSpacing.x5,
                  compact
                      ? AppSpacing.x1_5
                      : AppInputTokens.concertComposerBottomPadding,
                ),
                child: MessageInputBar(
                  key: const ValueKey('concert_chat_composer'),
                  concert: true,
                  controller: controller,
                  hintText: '궁금한 점을 입력해 주세요.',
                  sendLabel: '메시지 보내기',
                  enabled: onSend != null,
                  onSend: onSend,
                  invalid: invalid,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
