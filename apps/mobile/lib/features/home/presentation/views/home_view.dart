import 'package:flutter/material.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';

/// 하단 탭 홈. 앱 조립부가 제공한 카드만 표시하며 다른 기능을 import하지 않는다.
class HomeView extends StatelessWidget {
  const HomeView({super.key, this.concert, this.devControls});

  final Widget? concert;
  final Widget? devControls;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: concert == null && devControls == null
            ? Padding(
                padding: const EdgeInsets.all(AppSpacing.x4),
                child: Text('홈', style: context.textStyles.head),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.x4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.x4,
                  children: [
                    Text('홈', style: context.textStyles.head),
                    if (concert case final card?) card,
                    if (devControls case final controls?) controls,
                  ],
                ),
              ),
      ),
    );
  }
}
