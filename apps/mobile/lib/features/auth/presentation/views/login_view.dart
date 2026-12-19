import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:social_signin_kit/social_signin_kit.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_social_login_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/highfive_brand_mark.dart';
import '../../models/login_failure.dart';
import '../../models/next_step.dart';
import '../../models/session_notice.dart';
import '../../models/social_provider.dart';
import '../../models/term.dart';
import '../view_models/login_view_model.dart';
import '../view_models/session_notice_view_model.dart';
import '../view_models/session_view_model.dart';
import 'account_restricted_view.dart';
import 'terms_agreement_sheet.dart';

/// 로그인 화면 (Figma `계정-회원가입`, 라이트 `1372:6594`, 다크 `2216:140022`).
/// 시안에서 정한 화면 전용 치수는 [_Draft]에 모은다.
/// 소셜 버튼은 기존 로그인 ViewModel에 제공자 선택을 전달한다.
///
/// 로그인했지만 약관 동의 전(`nextStep` terms)이면 라우터가 이 화면에 머물게 하고,
/// 이 화면이 약관 동의 시트를 띄운다 (docs/api/terms.md). [holdTerms]인 동안은 미룬다.
///
/// 서버가 세션을 끝낸 이유가 남아 있으면 안내한다. 다른 기기 로그인은 팝업(Figma 2216:140207),
/// 이용 제한은 로그인 화면 대신 제한 안내 화면(2612:32990)이다.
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
    LoginFailureReason.restricted => '이용이 제한된 계정이에요.',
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

  /// 다른 기기 로그인 팝업이 떠 있는지. 같은 안내를 두 번 띄우지 않는다.
  var _showingOtherDevice = false;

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
    ref.listenManual(
      sessionNoticeProvider,
      (_, notice) => _showOtherDeviceNotice(notice),
      fireImmediately: true,
    );
  }

  void _showOtherDeviceNotice(SessionNotice? notice) {
    if (notice is! OtherDeviceLoginNotice || _showingOtherDevice) return;
    _showingOtherDevice = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await showAppDialog(
        context,
        title: '다른 기기에서 로그인했어요',
        message: '동시에 한 기기에서만 쓸 수 있어 로그아웃됐어요.',
        notice: '본인이 아니라면 다시 로그인한 뒤\n소셜 계정 비밀번호를 바꿔 주세요.',
        confirmLabel: '다시 로그인',
        raisedSurface: true,
      );
      if (!mounted) return;
      _showingOtherDevice = false;
      ref.read(sessionNoticeProvider.notifier).dismiss();
    });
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
        scrollable: true,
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

    if (ref.watch(sessionNoticeProvider) case AccountRestrictedNotice(
      :final restriction,
    )) {
      return AccountRestrictedView(
        restriction: restriction,
        onClose: ref.read(sessionNoticeProvider.notifier).dismiss,
      );
    }

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 화면이 짧아지면 로고 위 여백부터 줄인다. 버튼은 큰 글자에서
            // 여러 줄이 될 수 있어 실제 콘텐츠 높이만큼 스크롤을 허용한다.
            final topSpace =
                (_Draft.introTop +
                        constraints.maxHeight -
                        _Draft.referenceContentHeight)
                    .clamp(0.0, _Draft.introTop)
                    .toDouble();
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                        top: topSpace,
                        bottom: AppSpacing.x8,
                      ),
                      child: const _Intro(key: LoginView.introKey),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppSocialLoginButton(
                          key: LoginView.buttonKey(SocialProvider.kakao),
                          social: Social.kakao,
                          logo: 'assets/brand/login_kakao.png',
                          label: '카카오톡으로 계속하기',
                          loading: pending == SocialProvider.kakao,
                          onPressed: () => login(SocialProvider.kakao),
                        ),
                        if (defaultTargetPlatform !=
                            TargetPlatform.android) ...[
                          const SizedBox(height: AppSpacing.x2_5),
                          AppSocialLoginButton(
                            key: LoginView.buttonKey(SocialProvider.apple),
                            social: Social.apple,
                            logo: 'assets/brand/login_apple.png',
                            label: 'Apple로 계속하기',
                            loading: pending == SocialProvider.apple,
                            onPressed: () => login(SocialProvider.apple),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.x2_5),
                        AppSocialLoginButton(
                          key: LoginView.buttonKey(SocialProvider.google),
                          social: Social.google,
                          logo: 'assets/brand/login_google.png',
                          label: 'Google로 계속하기',
                          loading: pending == SocialProvider.google,
                          onPressed: () => login(SocialProvider.google),
                        ),
                        const SizedBox(height: _Draft.helpGap),
                        Text(
                          '로그인에 문제가 있으신가요?',
                          textAlign: TextAlign.center,
                          style: context.textStyles.body1Medium.copyWith(
                            color: context.colors.mutedCaption,
                          ),
                        ),
                        const SizedBox(height: _Draft.helpBottom),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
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
  static const referenceContentHeight = 734.0; // 812pt 화면에서 상·하단 안전 영역 제외
  static const introTop = 119.0; // 상태 표시줄 아래 → 로고 (시안 top 163 - 44)
  static const helpGap = 29.0; // 마지막 버튼 → 도움말 글자 위
  static const helpBottom = 57.0; // 도움말 아래 여백 (버튼 아래 110 - 위 여백 29 - 본문 24)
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
