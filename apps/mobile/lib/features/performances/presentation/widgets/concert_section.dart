import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';

/// 정보 탭의 구역 하나 (Figma `Wrap`·`Section`, 2217:122828·2217:123297): 제목과 내용.
/// Figma: 사방 여백 20, 제목과 내용 사이 16.
class ConcertSection extends StatelessWidget {
  const ConcertSection({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.summary,
    this.compact = false,
  });

  final String title;
  final Widget child;
  final Widget? trailing;
  final String? summary;

  /// 판매 카드 아래 공연 정보는 구분 띠와 본문 크기 제목을 사용한다 (Figma 2216:135684).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.x5,
        compact ? AppSpacing.x3 : AppSpacing.x5,
        AppSpacing.x5,
        AppSpacing.x5,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x4,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.x2,
                  runSpacing: AppSpacing.x2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          (compact
                                  ? context.textStyles.body1Bold
                                  : context.textStyles.title1Bold)
                              .copyWith(color: context.colors.labelNormal),
                    ),
                    if (summary case final summary?)
                      Text(
                        summary,
                        style: context.textStyles.caption1Medium.copyWith(
                          color: context.colors.labelAlternative,
                        ),
                      ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          child,
        ],
      ),
    );
  }
}
