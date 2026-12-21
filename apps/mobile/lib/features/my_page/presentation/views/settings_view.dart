import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/sdk/mail_composer.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/list/notification_row.dart';
import '../../../auth/models/social_provider.dart';

/// 설정 화면 (Figma 1698:8936). 홈 상단 톱니에서 열린다.
///
/// 알림 토글은 알림 기능의 섹션을, 탈퇴하기는 계정 기능의 줄을, 로그아웃·약관 화면은
/// 세션·라우팅을 바꾸는 일이라 라우터가 넣는다 (다른 기능의 presentation을 import하지 않는다).
///
/// 공지사항은 연결할 화면·API가 아직 없어 "준비 중" 안내만 보인다.
class SettingsView extends StatelessWidget {
  const SettingsView({
    super.key,
    required this.onBack,
    required this.onSignOut,
    required this.onOpenTerms,
    required this.onOpenPrivacy,
    required this.notifications,
    required this.withdrawal,
    this.analyticsConsent,
    this.loginProvider,
    this.appVersion,
    this.openMail = openMailTo,
  });

  final VoidCallback onBack;
  final VoidCallback onSignOut;

  /// 이용약관 · 개인정보 처리방침.
  final VoidCallback onOpenTerms;
  final VoidCallback onOpenPrivacy;

  /// "알림" 묶음 줄들 (푸시 알림 받기 + 종류별 토글).
  final Widget notifications;

  /// "탈퇴하기" 줄.
  final Widget withdrawal;

  /// "서비스 이용 분석 허용" 토글. 분석 설정을 앱이 갖고 있어 라우터가 넣는다.
  final Widget? analyticsConsent;

  /// 로그인한 소셜 계정. 이전 버전에서 로그인해 모르면 null이라 "계정" 묶음을 숨긴다.
  final SocialProvider? loginProvider;

  /// 예: `0.1.0`. 읽는 중이면 null이라 줄을 비워 둔다.
  final String? appVersion;

  /// 문의하기로 메일 앱을 연다. 열지 못하면 false. 테스트는 바꿔 끼운다.
  final Future<bool> Function(String address) openMail;

  /// 문의하기 받는 곳 (명세).
  static const supportEmail = supportEmailAddress;

  static const signOutKey = ValueKey('settings_signOut');
  static const versionKey = ValueKey('settings_version');
  static const loginAccountKey = ValueKey('settings_loginAccount');
  static const contactKey = ValueKey('settings_contact');

  static String providerLabel(SocialProvider provider) => switch (provider) {
    SocialProvider.kakao => '카카오톡',
    SocialProvider.apple => 'Apple',
    SocialProvider.google => 'Google',
  };

  @override
  Widget build(BuildContext context) {
    final loginProvider = this.loginProvider;

    Future<void> confirmSignOut() async {
      if (await showAppDialog(
        context,
        title: '로그아웃할까요?',
        cancelLabel: '취소',
        confirmLabel: '로그아웃',
      )) {
        onSignOut();
      }
    }

    // 메일 앱이 없으면(시뮬레이터 등) 주소를 복사해 둔다.
    Future<void> contact() async {
      if (await openMail(supportEmail)) return;
      await Clipboard.setData(const ClipboardData(text: supportEmail));
      if (context.mounted) {
        showAppToast(context, '메일 주소를 복사했어요. $supportEmail');
      }
    }

    return Scaffold(
      appBar: AppTopBar(
        title: '설정',
        leading: AppIconButton(
          icon: const AppIcon(AppIcons.arrowBack),
          tooltip: '뒤로',
          onPressed: onBack,
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          children: [
            const _SectionTitle('알림'),
            notifications,
            if (loginProvider != null) ...[
              const _SectionTitle('계정'),
              NotificationSettingRow.text(
                key: loginAccountKey,
                title: '로그인 계정',
                value: providerLabel(loginProvider),
              ),
            ],
            const _SectionTitle('안내'),
            NotificationSettingRow.next(
              title: '공지사항',
              onTap: () => showAppToast(context, '준비 중이에요.'),
            ),
            NotificationSettingRow.next(title: '이용약관', onTap: onOpenTerms),
            NotificationSettingRow.next(
              title: '개인정보 처리방침',
              onTap: onOpenPrivacy,
            ),
            ?analyticsConsent,
            NotificationSettingRow.text(
              key: versionKey,
              title: '앱 버전',
              value: appVersion == null ? '' : 'v$appVersion',
            ),
            const _SectionTitle('고객지원'),
            NotificationSettingRow.next(
              key: contactKey,
              title: '문의하기',
              onTap: contact,
            ),
            NotificationSettingRow.next(
              key: signOutKey,
              title: '로그아웃',
              onTap: confirmSignOut,
            ),
            withdrawal,
            const SizedBox(height: AppSpacing.x5),
          ],
        ),
      ),
    );
  }
}

/// 묶음 머리글 (알림 · 계정 · 안내 · 고객지원).
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.x5,
        AppSpacing.x6,
        AppSpacing.x5,
        AppSpacing.x1,
      ),
      child: Semantics(
        header: true,
        child: Text(
          label,
          style: context.textStyles.caption1Medium.copyWith(
            color: context.colors.labelAlternative,
          ),
        ),
      ),
    );
  }
}
