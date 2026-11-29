import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_progress_bar.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/onboarding/onboarding_option_card.dart';

/// 온보딩 밴드 시작: 새 밴드 만들기 또는 코드로 합류하기
/// (Figma `온보딩-계정생성-새밴드만들기`, node `2216:140356`).
///
/// "새 밴드 만들기"를 누르면 밴드 정보 1로 간다.
/// 코드로 합류하기는 다음 작업(기능명세서 5)에서 연결한다. 그때까지 입력칸과 "다음"을 꺼 둔다.
class BandStartView extends StatelessWidget {
  const BandStartView({super.key, required this.onCreate});

  /// 새 밴드 만들기. 라우터가 밴드 정보 1을 위에 쌓는다.
  final VoidCallback onCreate;

  static const createCardKey = ValueKey('band_start_create');
  static const codeFieldKey = ValueKey('band_start_code');
  static const nextButtonKey = ValueKey('band_start_next');

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.x5),
              const AppStepProgress(current: 2, total: 3),
              Text(
                '2 / 3 단계',
                style: textStyles.caption1Regular.copyWith(
                  color: colors.labelAlternative,
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.x8 + AppSpacing.x4,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.x5,
                    children: [
                      Text(
                        '밴드를 새로 만들거나,\n이미 생성된 밴드에 참여해보세요.',
                        style: textStyles.head.copyWith(
                          color: colors.labelNormal,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.x8 + AppSpacing.x6),
                      OnboardingOptionCard(
                        key: createCardKey,
                        title: '새 밴드 만들기',
                        description: '우리 밴드 프로필을 처음부터 만들어요.',
                        onTap: onCreate,
                      ),
                      const OnboardingOptionCard(
                        title: '코드로 합류하기',
                        description: '대표자에게 받은 4자리 코드를 입력해요.',
                        type: OnboardingOptionType.code,
                        // 합류(기능명세서 5) 전까지 꺼 둔다.
                        codeField: AppTextField(
                          key: codeFieldKey,
                          hintText: '4자리 코드를 입력해 주세요.',
                          enabled: false,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: AppSpacing.x2),
                child: Row(
                  spacing: AppSpacing.x2_5,
                  children: [
                    // 앞 단계(개인 프로필)는 이미 저장되어 되돌릴 수 없다. 기획 확인 전까지 막아 둔다.
                    Expanded(
                      child: AppButton(
                        label: '이전',
                        variant: AppButtonVariant.weak,
                        onPressed: null,
                      ),
                    ),
                    // 코드로 합류하기용. 합류 작업에서 켠다.
                    Expanded(
                      child: AppButton(
                        key: nextButtonKey,
                        label: '다음',
                        onPressed: null,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
