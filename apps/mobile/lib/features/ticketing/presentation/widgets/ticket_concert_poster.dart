import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_typography.dart';

class TicketConcertPoster extends StatelessWidget {
  const TicketConcertPoster({
    super.key,
    required this.url,
    this.compact = false,
  });

  final String? url;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(url?.trim() ?? '');
    final hasImage =
        uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
    final fallback = Center(
      child: Text(
        compact ? '포스터' : '포스터 이미지',
        textAlign: TextAlign.center,
        style:
            (compact
                    ? context.textStyles.caption1Regular
                    : context.textStyles.body1Regular)
                .copyWith(color: context.colors.labelNeutral),
      ),
    );
    return AspectRatio(
      // 관객 티켓 미리보기의 전폭 포스터(375 × 210).
      aspectRatio: compact ? 62 / 86 : 375 / 210,
      child: ColoredBox(
        color: context.colors.fillStrong,
        child: hasImage
            ? Image.network(
                uri.toString(),
                fit: BoxFit.cover,
                semanticLabel: '공연 포스터',
                frameBuilder: (context, child, frame, loaded) =>
                    loaded || frame != null ? child : fallback,
                errorBuilder: (_, _, _) => fallback,
              )
            : fallback,
      ),
    );
  }
}
