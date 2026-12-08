import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/highfive_brand_mark.dart';
import '../../models/login_failure.dart';
import '../../models/next_step.dart';
import '../../models/social_provider.dart';
import '../../models/term.dart';
import '../view_models/login_view_model.dart';
import '../view_models/session_view_model.dart';
import 'terms_agreement_sheet.dart';

/// 로그인 화면 (Figma `계정-회원가입`, 라이트 `1372:6594`, 다크 `2216:140022`).
/// 시안에서 정한 화면 전용 치수는 [_Draft]에 모은다.
/// 소셜 로그인 SDK를 붙이기 전이라 어느 버튼이든 임시 토큰으로 로그인한다 (`AuthService`).
///
/// 로그인했지만 약관 동의 전(`nextStep` terms)이면 라우터가 이 화면에 머물게 하고,
/// 이 화면이 약관 동의 시트를 띄운다 (docs/api/terms.md). [holdTerms]인 동안은 미룬다.
class LoginView extends ConsumerStatefulWidget {
  const LoginView({
    super.key,
    required this.onViewTerm,
    this.holdTerms = false,
  });

  /// 약관 동의 시트에서 "보기"를 눌렀다. 라우터가 약관 상세를 시트 위에 쌓는다.
  final ValueChanged<Term> onViewTerm;

  /// 로그인 직후 다른 안내(알림 허용 팝업)가 먼저 뜨는 동안 약관 동의 시트를 미룬다.
  /// false가 되면 그때 시트를 띄운다. 라우터가 정한다.
  final bool holdTerms;

  static ValueKey<String> buttonKey(SocialProvider provider) =>
      ValueKey('login_${provider.name}');
  static const introKey = ValueKey('login_intro');

  static String _failureMessage(LoginFailureReason reason) => switch (reason) {
    LoginFailureReason.socialAuthFailed => '소셜 로그인 인증에 실패했어요. 다시 시도해 주세요.',
    LoginFailureReason.withdrawn => '탈퇴한 계정이에요.',
    LoginFailureReason.network => '네트워크 상태를 확인하고 다시 시도해 주세요.',
    LoginFailureReason.unknown => '잠시 후 다시 시도해 주세요.',
  };

  @override
  ConsumerState<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends ConsumerState<LoginView> {
  GlobalKey? _termsSheetKey;

  /// 지금 계정이 약관 동의 전인지. 시트를 미루는 동안에도 기억해 둔다.
  var _needsTerms = false;

  @override
  void initState() {
    super.initState();
    // 로그인 직후(세션이 바뀔 때)와 앱을 다시 켜서 이 화면에 왔을 때(fireImmediately) 모두 본다.
    ref.listenManual(
      sessionProvider.select((session) {
        if (session.isLoading || session.hasError) return null;
        final account = session.value;
        return account?.nextStep == NextStep.terms
            ? account?.accessToken
            : null;
      }),
      (_, account) {
        _needsTerms = account != null;
        _updateTermsSheet(_needsTerms && !widget.holdTerms);
      },
      fireImmediately: true,
    );
  }

  @override
  void didUpdateWidget(LoginView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.holdTerms == widget.holdTerms) return;
    final show = _needsTerms && !widget.holdTerms;
    // 이미 같은 상태면 시트를 닫았다 다시 열지 않는다.
    if (show != (_termsSheetKey != null)) _updateTermsSheet(show);
  }

  /// 로그인 화면에 계속 머무르는 계정 교체·오류에서도 이전 계정의 시트를 닫는다.
  void _updateTermsSheet(bool needsTerms) {
    final previous = _termsSheetKey;
    final next = _termsSheetKey = needsTerms ? GlobalKey() : null;
    if (previous == null && next == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sheet = previous?.currentContext;
      if (sheet != null) {
        final route = ModalRoute.of(sheet);
        if (route != null && route.isActive) {
          route.navigator?.removeRoute(route);
        }
      }
      if (!mounted || next == null || next != _termsSheetKey) return;
      showAppBottomSheet<void>(
        context,
        isDismissible: false,
        enableDrag: false,
        builder: (_) =>
            TermsAgreementSheet(key: next, onViewTerm: widget.onViewTerm),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(loginViewModelProvider).pending;
    void login(SocialProvider provider) =>
        ref.read(loginViewModelProvider.notifier).login(provider);

    ref.listen(loginViewModelProvider.select((state) => state.failure), (
      _,
      failure,
    ) {
      // 오류 안내 시안이 아직 없어 공통 Dialog로 알린다. 문구는 docs/api/auth-login.md "에러".
      if (failure != null) {
        showAppDialog(
          context,
          title: '로그인하지 못했어요',
          message: LoginView._failureMessage(failure),
          confirmLabel: '확인',
        );
      }
    });

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          // 시안처럼 소개는 위에, 버튼은 아래에 고정하고 남는 높이는 그 사이로 간다.
          // 화면이 짧으면 로고 위 여백부터 줄이고, 소개 ↔ 버튼 사이는 최소 x8을 지킨다.
          // 그래도 모자라면 스크롤한다.
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.x5,
                  ),
                  child: Column(
                    children: [
                      const Expanded(
                        child: Column(
                          children: [
                            Flexible(
                              child: _ShrinkableSpace(
                                maxHeight: _Draft.introTop,
                              ),
                            ),
                            _Intro(key: LoginView.introKey),
                            // 남는 높이는 이 아래(버튼 위)에 생긴다.
                            SizedBox(height: AppSpacing.x8),
                          ],
                        ),
                      ),
                      _LoginButtonTheme(
                        child: Column(
                          children: [
                            _LoginButton(
                              key: LoginView.buttonKey(SocialProvider.kakao),
                              label: '카카오톡으로 계속하기',
                              variant: AppButtonVariant.fill,
                              loading: pending == SocialProvider.kakao,
                              onPressed: () => login(SocialProvider.kakao),
                            ),
                            const SizedBox(height: AppSpacing.x2_5),
                            _LoginButton(
                              key: LoginView.buttonKey(SocialProvider.apple),
                              label: 'Apple로 계속하기',
                              variant: AppButtonVariant.weak,
                              loading: pending == SocialProvider.apple,
                              onPressed: () => login(SocialProvider.apple),
                            ),
                            const SizedBox(height: AppSpacing.x2_5),
                            _LoginButton(
                              key: LoginView.buttonKey(SocialProvider.google),
                              label: 'Google로 계속하기',
                              variant: AppButtonVariant.weak,
                              loading: pending == SocialProvider.google,
                              onPressed: () => login(SocialProvider.google),
                            ),
                          ],
                        ),
                      ),
                      // 시안처럼 버튼은 아래에서 고정 거리에 둔다.
                      SizedBox(
                        height: _Draft.buttonsBottom,
                        child: Column(
                          children: [
                            const SizedBox(height: _Draft.helpGap),
                            // 누르면 어디로 갈지 정해지지 않아 아직 글자만 둔다.
                            Text(
                              '로그인에 문제가 있으신가요?',
                              textAlign: TextAlign.center,
                              style: context.textStyles.body1Medium.copyWith(
                                color: context.colors.mutedCaption,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 공통 규격과 다른 로그인 시안의 배치와 글자 치수.
abstract final class _Draft {
  static const titleSize = 26.0;
  static const subtitleLineHeight = 1.5;
  static const logoGap = 28.0; // 로고 ↔ 제목
  static const iconSize = 26.0; // 버튼 안 브랜드 로고
  static const introTop = 119.0; // 상태 표시줄 아래 → 로고 (시안 top 163 - 44)
  static const helpGap = 29.0; // 마지막 버튼 → 도움말 글자 위
  static const buttonsBottom = 110.0; // 마지막 버튼 → 홈 인디케이터 위 (시안 144 - 34)
}

/// 공용 버튼에 현재 팔레트의 소셜 로그인 색과 SemiBold 글자 스타일을 적용한다.
class _LoginButtonTheme extends StatelessWidget {
  const _LoginButtonTheme({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final textStyles = context.textStyles;
    return Theme(
      data: theme.copyWith(
        extensions: [
          ...theme.extensions.values,
          colors.copyWith(
            actionFill: colors.brandedActionFill,
            actionForeground: colors.brandedActionForeground,
            weakActionForeground: colors.outlinedActionText,
            weakActionBorder: colors.outlinedActionBorder,
          ),
          textStyles.copyWith(
            title2Bold: textStyles.title2SemiBold,
            title2Regular: textStyles.title2SemiBold,
          ),
        ],
      ),
      child: child,
    );
  }
}

/// [maxHeight]까지 차지하고 자리가 모자라면 0까지 줄어드는 빈칸. `Flexible` 안에 둔다.
/// 크기 계산(intrinsic)에서는 0으로 잡혀, 짧은 화면에서 스크롤보다 이 칸이 먼저 줄어든다.
class _ShrinkableSpace extends StatelessWidget {
  const _ShrinkableSpace({required this.maxHeight});

  final double maxHeight;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: maxHeight),
    child: const SizedBox(height: double.infinity),
  );
}

/// 로고와 소개 문구.
class _Intro extends StatelessWidget {
  const _Intro({super.key});

  /// Figma Logo 자리 크기.
  static const _logoSize = 100.0;

  @override
  Widget build(BuildContext context) {
    final textStyles = context.textStyles;
    return Column(
      children: [
        const SizedBox.square(
          dimension: _logoSize,
          child: FittedBox(child: HighfiveBrandMark()),
        ),
        const SizedBox(height: _Draft.logoGap),
        Text(
          '음악이 통하는 순간\n우리는 한 팀!',
          textAlign: TextAlign.center,
          style: textStyles.head.copyWith(
            fontSize: _Draft.titleSize,
            fontWeight: FontWeight.w700,
            color: context.colors.labelStrong,
          ),
        ),
        const SizedBox(height: AppSpacing.x3),
        Text(
          '함께 연주할 동료를 만나고\n잊지 못할 순간을 만들어 보세요.',
          textAlign: TextAlign.center,
          style: textStyles.body1Medium.copyWith(
            height: _Draft.subtitleLineHeight,
            color: context.colors.mutedCaption,
          ),
        ),
      ],
    );
  }
}

/// 가로를 채우는 소셜 로그인 버튼. 누른 버튼만 로딩으로 보인다.
/// 다른 버튼은 모양을 그대로 두고, 로그인 중에 눌리면 ViewModel이 무시한다.
class _LoginButton extends StatelessWidget {
  const _LoginButton({
    super.key,
    required this.label,
    required this.variant,
    required this.loading,
    required this.onPressed,
  });

  final String label;
  final AppButtonVariant variant;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: AppButton(
        label: label,
        variant: variant,
        loading: loading,
        onPressed: onPressed,
        // 브랜드 로고가 나오기 전 자리 표시 (Figma도 회색 상자).
        icon: ColoredBox(color: context.colors.lineStrong),
        iconSize: _Draft.iconSize,
        iconGap: AppSpacing.x2_5,
      ),
    );
  }
}
