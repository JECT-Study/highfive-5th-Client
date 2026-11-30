import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import 'entry_dev_cases_panel.dart';

/// Figma 2217:124685의 대기 구조. 사각형은 입력 기능이 없는 표시용 영역이다.
class EntryScanWaiting extends StatelessWidget {
  const EntryScanWaiting({
    super.key,
    required this.onScan,
    required this.onDenied,
    required this.onSearch,
  });

  final ValueChanged<String> onScan;
  final VoidCallback onDenied;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x8),
          child: AspectRatio(
            key: const ValueKey('entry_scan_placeholder'),
            aspectRatio: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.backgroundAlternative,
                borderRadius: BorderRadius.circular(AppRadius.xl),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.x4),
                  child: Text(
                    '스캔 영역 프리뷰\n카메라는 작동하지 않습니다',
                    textAlign: TextAlign.center,
                    style: context.textStyles.body1Medium.copyWith(
                      color: context.colors.labelNormal,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Text(
          '예시 티켓으로 입장 정보를 확인해 주세요.\n실제 QR 인식 없이 합성 결과를 표시합니다.',
          key: const ValueKey('entry_scan_instruction'),
          textAlign: TextAlign.center,
          style: context.textStyles.body1Regular.copyWith(
            color: context.colors.labelAlternative,
          ),
        ),
        AppButton(
          key: const ValueKey('entry_case_guest_1'),
          label: '예시 티켓 확인',
          onPressed: () => onScan('demo-unit-1'),
        ),
        AppButton(
          key: const ValueKey('entry_name_search'),
          label: '이름으로 찾기',
          variant: AppButtonVariant.weak,
          onPressed: onSearch,
        ),
        EntryDevCasesPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x4,
            children: [
              for (final sample in const [
                (
                  key: 'entry_case_guest_2',
                  label: '같은 신청 · 두 번째 티켓 / 재스캔',
                  ticket: 'demo-unit-2',
                ),
                (
                  key: 'entry_case_wrong_concert',
                  label: '다른 공연 티켓',
                  ticket: 'demo-other',
                ),
                (
                  key: 'entry_case_unknown',
                  label: '미등록 티켓',
                  ticket: 'demo-unknown',
                ),
                (
                  key: 'entry_case_expired',
                  label: '만료 티켓',
                  ticket: 'demo-expired',
                ),
                (
                  key: 'entry_case_cancelled',
                  label: '취소된 신청',
                  ticket: 'demo-cancelled',
                ),
                (
                  key: 'entry_case_unpaid',
                  label: '입금 대기 신청',
                  ticket: 'demo-pending',
                ),
              ])
                AppButton(
                  key: ValueKey(sample.key),
                  label: sample.label,
                  variant: AppButtonVariant.weak,
                  onPressed: () => onScan(sample.ticket),
                ),
              AppButton(
                key: const ValueKey('entry_case_denied'),
                label: '합성 담당자 권한 상실',
                variant: AppButtonVariant.weak,
                onPressed: onDenied,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
