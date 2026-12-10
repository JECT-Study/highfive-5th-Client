import 'package:flutter/material.dart';

import '../../../../core/sdk/mail_composer.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../models/account_restriction.dart';

/// 이용이 제한된 계정 안내 (Figma `공통-이용제한당한 회원 안내` 2612:32990).
/// 서버가 이미 세션을 끝냈으므로 "로그아웃"은 안내를 닫고 로그인 화면으로 돌아간다.
class AccountRestrictedView extends StatelessWidget {
  const AccountRestrictedView({
    super.key,
    required this.restriction,
    required this.onClose,
    this.openMail = openMailTo,
  });

  final AccountRestriction restriction;
  final VoidCallback onClose;
  final Future<bool> Function(String address, {String? subject, String? body})
  openMail;

  static const reasonKey = ValueKey('accountRestricted_reason');
  static const periodKey = ValueKey('accountRestricted_period');
  static const emailKey = ValueKey('accountRestricted_email');
  static const contactKey = ValueKey('accountRestricted_contact');
  static const closeKey = ValueKey('accountRestricted_close');

  static const _topSpace = 120.0; // Figma: TopSpacer

  /// 제한 기간 칸. 끝나는 날이 없으면 시안이 없어 "무기한"으로 적는다.
  static String periodLabel(DateTime? until) {
    if (until == null) return '무기한';
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    return '${until.year}.${twoDigits(until.month)}.${twoDigits(until.day)}까지';
  }

  Future<void> _contact(BuildContext context, String address) async {
    final opened = await openMail(address, subject: '하이파이브 이용 제한 문의');
    if (opened || !context.mounted) return;
    await showAppDialog(
      context,
      title: '메일 앱을 열 수 없어요',
      message: '사용하시는 메일에서 $address 로 문의해 주세요.',
      confirmLabel: '확인',
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final address = restriction.contactEmail ?? supportEmailAddress;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: _topSpace),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.x5,
                        vertical: AppSpacing.x4,
                      ),
                      child: Column(
                        spacing: AppSpacing.x2,
                        children: [
                          AppIcon(
                            AppIcons.exclamation,
                            color: colors.statusDestructive,
                          ),
                          Text(
                            '서비스 이용이 제한된 계정이에요',
                            textAlign: TextAlign.center,
                            style: textStyles.title1Bold.copyWith(
                              color: colors.labelNormal,
                            ),
                          ),
                          Text(
                            '운영 정책을 위반한 내용이 확인되어\n이용이 제한되었어요.',
                            textAlign: TextAlign.center,
                            style: textStyles.caption1Regular.copyWith(
                              color: colors.labelAlternative,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.x5,
                        0,
                        AppSpacing.x5,
                        AppSpacing.x4,
                      ),
                      child: _RestrictionTable(
                        rows: [
                          (
                            key: reasonKey,
                            label: '제한 사유',
                            value: restriction.reason,
                          ),
                          (
                            key: periodKey,
                            label: '제한 기간',
                            value: periodLabel(restriction.until),
                          ),
                          (key: emailKey, label: '문의', value: address),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.x5,
                        0,
                        AppSpacing.x5,
                        AppSpacing.x4,
                      ),
                      child: AppNotice(
                        message: '이의가 있으면 운영자 이메일로 문의해 주세요.',
                        backgroundColor: colors.fillStrong,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.x5,
                AppSpacing.x3,
                AppSpacing.x5,
                AppSpacing.x3,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.x2,
                children: [
                  AppButton(
                    key: contactKey,
                    label: '운영자에게 문의하기',
                    onPressed: () => _contact(context, address),
                  ),
                  AppButton(
                    key: closeKey,
                    label: '로그아웃',
                    variant: AppButtonVariant.weak,
                    onPressed: onClose,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Figma `InfoTable`: 줄 사이 구분선, 위아래 14·양옆 16, 왼쪽 이름과 오른쪽 값.
class _RestrictionTable extends StatelessWidget {
  const _RestrictionTable({required this.rows});

  final List<({Key key, String label, String value})> rows;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, row) in rows.indexed) ...[
            if (index > 0)
              Divider(height: 1, thickness: 1, color: colors.lineNormal),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.x4,
                vertical: AppSpacing.x3_5,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.x2_5,
                children: [
                  Text(
                    row.label,
                    style: textStyles.body1Regular.copyWith(
                      color: colors.labelAlternative,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      row.value,
                      key: row.key,
                      textAlign: TextAlign.right,
                      style: textStyles.body1Medium.copyWith(
                        color: colors.labelNormal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
