import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/highfive_brand_mark.dart';

/// 세션 복원 중에는 정적 마크를 유지한다. 앱 이름은 첫 실행 인터랙션에서만 보인다.
class SplashView extends StatelessWidget {
  const SplashView({super.key, this.progress = 1, this.showAppName = false});

  final double progress;
  final bool showAppName;

  @override
  Widget build(BuildContext context) {
    final colors =
        Theme.of(context).extension<AppColors>() ?? AppColors.concertDark;
    final reveal = const Interval(
      .425,
      .625,
      curve: Curves.easeOut,
    ).transform(progress);
    return ColoredBox(
      color: colors.brandCanvas,
      child: Center(
        child: Stack(
          alignment: Alignment.topLeft,
          clipBehavior: Clip.none,
          children: [
            HighfiveBrandMark(progress: progress),
            if (showAppName)
              Positioned(
                // Figma Brand 프레임에서 로고(132×106)의 아래 20px에 배치한 워드마크.
                top: 126,
                left: 7,
                width: 118,
                height: 38,
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity: reveal,
                    child: Transform.translate(
                      offset: Offset(0, 10 * (1 - reveal)),
                      child: HighfiveWordmark(color: colors.brandOnCanvas),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
