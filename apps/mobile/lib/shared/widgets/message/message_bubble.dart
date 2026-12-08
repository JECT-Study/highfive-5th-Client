import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../app_tag.dart';

/// 말풍선 방향 (Figma MessageContainer `Property 1`).
/// sent = Sent(내가 보냄, 오른쪽), received = Received(받음, 왼쪽).
enum MessageBubbleDirection { sent, received }

/// Figma `MessageContainer` (메시지). 채팅 말풍선 하나와 보낸 시각.
///
/// 받은 말풍선 위에는 보낸 사람 이름([senderName], Figma Show Band Name)과
/// 밴드 태그([bandLabel], Show Band Tag)를 붙인다.
/// Figma 설명: 합동공연 팀 채팅은 밴드 태그를 켜고 문의 채팅은 끈다. 팀 채팅에서 우리 팀 메시지는 이름만 보인다.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.direction,
    required this.message,
    required this.time,
    this.senderName,
    this.bandLabel,
    this.concert = false,
  });

  // Figma 2216:138342의 본문은 넓은 화면에서도 한 줄 최대 299pt다.
  static const _concertTextMaxWidth = 299.0;

  final MessageBubbleDirection direction;
  final String message;
  final bool concert;

  /// 보낸 시각 (예: 오후3:31).
  final String time;

  /// 받은 말풍선 위 보낸 사람 이름. 보낸 말풍선에는 그리지 않는다.
  final String? senderName;

  /// 이름 옆 밴드 태그 (예: 오프비트 대표). [senderName]이 있을 때만 보인다.
  final String? bandLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final sent = direction == MessageBubbleDirection.sent;
    final corner = Radius.circular(concert ? AppRadius.xl : AppRadius.lg);
    final tag = switch (bandLabel) {
      final String label => AppTag(
        label: label,
        size: AppTagSize.large,
        backgroundColor: colors.fillEmphasis,
      ),
      null => null,
    };

    // Figma: 보낸 말풍선은 오른쪽 아래, 받은 말풍선은 왼쪽 아래 모서리만 각지다.
    final decoration = BoxDecoration(
      color: colors.fillEmphasis,
      borderRadius: BorderRadius.only(
        topLeft: corner,
        topRight: corner,
        bottomLeft: sent ? corner : Radius.zero,
        bottomRight: sent ? Radius.zero : corner,
      ),
    );

    return Column(
      crossAxisAlignment: sent
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      spacing: AppSpacing.x1,
      children: [
        if (senderName case final name? when !sent)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x2_5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.x1_5,
              children: [
                Flexible(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textStyles.caption1Regular.copyWith(
                      color: colors.labelStrong,
                    ),
                  ),
                ),
                if (tag != null) concert ? Flexible(child: tag) : tag,
              ],
            ),
          ),
        Container(
          constraints: concert
              ? const BoxConstraints(
                  maxWidth: _concertTextMaxWidth + AppSpacing.x4_5 * 2,
                )
              : null,
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.x4_5,
            vertical: concert ? AppSpacing.x2_5 : AppSpacing.x3_5,
          ),
          decoration: decoration,
          child: Text(
            message,
            style: textStyles.body1Regular.copyWith(color: colors.labelNormal),
          ),
        ),
        Text(
          time,
          style: textStyles.caption1Regular.copyWith(
            color: colors.labelSupporting,
          ),
        ),
      ],
    );
  }
}
