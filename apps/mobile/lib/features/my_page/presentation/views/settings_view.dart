import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/list/notification_row.dart';

/// 설정 화면. 홈 상단 톱니에서 열린다.
///
/// 알림 토글은 알림 기능의 섹션을, 로그아웃은 세션을 바꾸는 일이라 라우터가 넣는다
/// (다른 기능의 presentation을 import하지 않는다).
///
/// 명세 없음: 공지사항·약관·문의하기·탈퇴하기는 연결할 화면·API가 아직 없어 "준비 중" 안내만 보인다.
/// 로그인 계정은 어떤 소셜 계정으로 들어왔는지 앱이 아직 저장하지 않아 뺐다.
class SettingsView extends StatelessWidget {
  const SettingsView({
    super.key,
    required this.onBack,
    required this.onSignOut,
    required this.notifications,
    this.appVersion,
  });

  final VoidCallback onBack;
  final VoidCallback onSignOut;

  /// "알림" 묶음 줄들 (푸시 알림 받기 + 종류별 토글).
  final Widget notifications;

  /// 예: `0.1.0`. 읽는 중이면 null이라 줄을 비워 둔다.
  final String? appVersion;

  static const signOutKey = ValueKey('settings_signOut');
  static const versionKey = ValueKey('settings_version');

  @override
  Widget build(BuildContext context) {
    void notReady() => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('준비 중이에요.')));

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
            const _SectionTitle('안내'),
            NotificationSettingRow.next(title: '공지사항', onTap: notReady),
            NotificationSettingRow.next(title: '이용약관', onTap: notReady),
            NotificationSettingRow.next(title: '개인정보 처리방침', onTap: notReady),
            NotificationSettingRow.text(
              key: versionKey,
              title: '앱 버전',
              value: appVersion == null ? '' : 'v$appVersion',
            ),
            const _SectionTitle('고객지원'),
            NotificationSettingRow.next(title: '문의하기', onTap: notReady),
            NotificationSettingRow.next(
              key: signOutKey,
              title: '로그아웃',
              onTap: confirmSignOut,
            ),
            NotificationSettingRow.next(title: '탈퇴하기', onTap: notReady),
            const SizedBox(height: AppSpacing.x5),
          ],
        ),
      ),
    );
  }
}

/// 묶음 머리글 (알림 · 안내 · 고객지원).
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
