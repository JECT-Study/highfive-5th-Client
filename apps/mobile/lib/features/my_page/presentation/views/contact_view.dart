import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/sdk/link_opener.dart';
import '../../../../core/sdk/phone_dialer.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/app_top_bar.dart';

/// 설정 > 문의하기 (Figma 3216:55469). 운영자 전화·오픈채팅을 보이고, 누르면 전화 앱·카카오톡을 연다.
///
/// 연락처는 서버 API 없이 시안 그대로 앱에 둔다. 열지 못하면 복사해 두고 알린다.
class ContactView extends StatelessWidget {
  const ContactView({
    super.key,
    required this.onBack,
    this.openDialer = openPhoneDialer,
    this.openLink = _openWeb,
  });

  final VoidCallback onBack;

  /// 전화 앱·링크를 연다. 열지 못하면 false. 테스트는 바꿔 끼운다.
  final Future<bool> Function(String number) openDialer;
  final Future<bool> Function(String url) openLink;

  static const phoneNumber = '010-3244-4988';
  static const openChatUrl = 'https://open.kakao.com/o/soeum';

  static const phoneRowKey = ValueKey('contact_phone');
  static const openChatRowKey = ValueKey('contact_openChat');

  static Future<bool> _openWeb(String url) => const LinkOpener().openWeb(url);

  Future<void> _open(
    BuildContext context, {
    required Future<bool> opened,
    required String copyText,
    required String copiedMessage,
  }) async {
    if (await opened) return;
    await Clipboard.setData(ClipboardData(text: copyText));
    if (context.mounted) showAppToast(context, copiedMessage);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppTopBar(
        title: '문의하기',
        leading: AppIconButton(
          icon: const AppIcon(AppIcons.arrowBack),
          tooltip: '뒤로',
          onPressed: onBack,
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.x6,
            AppSpacing.x5,
            AppSpacing.x6,
            AppSpacing.x5,
          ),
          children: [
            Text(
              '운영자 문의',
              // Figma Bold 15 → 단계에 있는 Title/2(B) 16.
              style: context.textStyles.title2Bold.copyWith(
                color: colors.labelNormal,
              ),
            ),
            const SizedBox(height: AppSpacing.x3),
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.backgroundAlternative,
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: Padding(
                // Figma 카드 위아래·줄 사이 14를 줄 자체의 터치 여백과 나눠 갖는다.
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.x2),
                child: Column(
                  children: [
                    _ContactRow(
                      key: phoneRowKey,
                      label: '전화',
                      value: phoneNumber,
                      onTap: () => _open(
                        context,
                        opened: openDialer(phoneNumber),
                        copyText: phoneNumber,
                        copiedMessage: '전화번호를 복사했어요.',
                      ),
                    ),
                    _ContactRow(
                      key: openChatRowKey,
                      label: '오픈채팅',
                      value: openChatUrl.replaceFirst('https://', ''),
                      onTap: () => _open(
                        context,
                        opened: openLink(openChatUrl),
                        copyText: openChatUrl,
                        copiedMessage: '오픈채팅 링크를 복사했어요.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 카드 안 한 줄: 왼쪽 56 폭 보조 글자, 오른쪽 값.
class _ContactRow extends StatelessWidget {
  const _ContactRow({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  static const _labelWidth = 56.0; // Figma: 라벨 칸 폭

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.x4,
          vertical: AppSpacing.x2,
        ),
        child: Row(
          spacing: AppSpacing.x4,
          children: [
            SizedBox(
              width: _labelWidth,
              child: Text(
                label,
                style: textStyles.body1Medium.copyWith(
                  color: colors.labelAssistive,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: textStyles.body1SemiBold.copyWith(
                  color: colors.labelNormal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
