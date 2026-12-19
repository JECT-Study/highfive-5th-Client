import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/highfive_brand_mark.dart';

/// 첫 실행과 세션 복원 모두 가운데 심볼만 표시한다. 복원 중에는 완성된 마크를 유지한다.
class SplashView extends StatelessWidget {
  const SplashView({super.key, this.progress = 1});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final colors =
        Theme.of(context).extension<AppColors>() ?? AppColors.concertDark;
    return ColoredBox(
      color: colors.brandCanvas,
      child: SafeArea(
        child: Center(child: HighfiveBrandMark(progress: progress)),
      ),
    );
  }
}
