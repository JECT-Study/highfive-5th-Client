import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/message/message_input_bar.dart';
import 'chat_read_only_notice.dart';

/// 권한은 저장소가 계산하고 화면은 그 결과만 표시한다.
/// 대표자에게는 입력창만, 팀원에게는 읽기 전용 한 줄만 보인다.
class ConcertChatFooter extends StatelessWidget {
  /// 입력창 위에 토스트를 띄울 때 비우는 높이.
  static const composerHeight =
      AppInputTokens.height + AppInputTokens.concertComposerBottomPadding;

  const ConcertChatFooter({
    super.key,
    required this.canSend,
    required this.controller,
    required this.onSend,
    this.controls = const [],
    this.invalid = false,
  });

  final bool canSend;
  final TextEditingController controller;
  final VoidCallback? onSend;
  final List<Widget> controls;

  /// 보낸 글이 거절돼 입력창을 오류로 표시한다 ([MessageInputBar.invalid]).
  final bool invalid;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!canSend || controls.isNotEmpty)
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
                    if (canSend)
                      const SizedBox(height: AppSpacing.x2)
                    else
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.x5,
                          vertical: AppSpacing.x3,
                        ),
                        child: ChatReadOnlyNotice(
                          key: ValueKey('concert_chat_read_only'),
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
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.x5,
                  0,
                  AppSpacing.x5,
                  AppInputTokens.concertComposerBottomPadding,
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
