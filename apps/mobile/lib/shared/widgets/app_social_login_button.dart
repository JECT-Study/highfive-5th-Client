import 'package:flutter/material.dart';
import 'package:social_signin_kit/social_signin_kit.dart';

import '../theme/app_component_tokens.dart';
import 'app_button.dart';

/// 제공자별 로그인 버튼에 앱 공통 로딩 모션을 적용한다.
class AppSocialLoginButton extends StatelessWidget {
  const AppSocialLoginButton({
    super.key,
    required this.social,
    required this.label,
    required this.logo,
    required this.loading,
    required this.onPressed,
  });

  final Social social;
  final String label;
  final String logo;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = TextButtonTheme.of(context);
    return TextButtonTheme(
      data: TextButtonThemeData(
        style: (theme.style ?? const ButtonStyle()).copyWith(
          foregroundBuilder: loading ? _loadingContent : null,
        ),
      ),
      child: SocialButton(
        social: social,
        logo: logo,
        label: label,
        locale: const Locale('ko'),
        size: AppButtonTokens.largeHeight,
        isLoading: loading,
        onPressed: onPressed,
      ),
    );
  }

  Widget _loadingContent(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
  ) {
    // 패키지가 정한 버튼 크기와 '로딩 중' 접근성 안내는 유지한다.
    // 기본 원형 표시의 프레임을 멈추고 공통 점 세 개만 그린다.
    return Stack(
      alignment: Alignment.center,
      children: [
        TickerMode(
          enabled: false,
          child: Visibility(
            visible: false,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            maintainSemantics: true,
            child: child!,
          ),
        ),
        ExcludeSemantics(
          child: AppButtonLoadingDots(
            color: socialLoginProviderData(social).foregroundColor,
          ),
        ),
      ],
    );
  }
}
