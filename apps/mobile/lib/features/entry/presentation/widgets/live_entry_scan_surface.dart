import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/show/show_top_bar.dart';
import '../../models/live_entry.dart';

/// Figma 3302:104336, 104445. 스캔과 완료 화면은 같은 다크 테마를 쓴다.
class LiveEntryScanSurface extends StatelessWidget {
  const LiveEntryScanSurface({
    super.key,
    required this.camera,
    required this.concertInfo,
    required this.status,
    required this.invalid,
    required this.onClose,
    required this.onSearch,
    this.notice,
    this.paused = false,
  });

  final Widget camera;
  final Widget? concertInfo;
  final Widget? notice;
  final LiveEntryStatus status;
  final bool invalid;
  final VoidCallback onClose;
  final VoidCallback? onSearch;
  final bool paused;

  static const _colors = AppColors.concertDark;
  static final _theme = AppTheme.concertDark.copyWith(
    extensions: [
      _colors.copyWith(
        inverseBackground: _colors.backgroundNormal,
        weakActionForeground: _colors.labelNormal,
      ),
      AppTextStyles.standard,
    ],
  );

  @override
  Widget build(BuildContext context) {
    final colors = _colors;
    final text = context.textStyles;
    return Theme(
      data: _theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: _NoticeOverlay(
          notice: notice,
          child: Scaffold(
            backgroundColor: colors.backgroundNormal,
            appBar: EntryTopBar(
              title: '현장 입장',
              closeTooltip: '닫기',
              onClose: onClose,
              subtitle: concertInfo,
            ),
            body: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.x5,
                        ),
                        child: Column(
                          children: [
                            _EntryCount(status: status),
                            if (status.overLimit) ...[
                              const SizedBox(height: AppSpacing.x3),
                              AppNotice(
                                message: '판매 한도 ${status.salesLimit}매를 초과했어요.',
                                type: AppNoticeType.warning,
                              ),
                            ],
                            const SizedBox(height: AppSpacing.x4),
                            Text(
                              '현장 결제는 스캔 전에 전액 입금을 확인해 주세요.',
                              key: const ValueKey('live_entry_scan_payment'),
                              textAlign: TextAlign.center,
                              style: text.body1SemiBold.copyWith(
                                color: colors.labelNormal,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.x4),
                            // Figma 스캔 프레임 SVG 고유 크기. 좁은 화면에서는 비율을 유지한다.
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 253),
                              child: AspectRatio(
                                aspectRatio: 253 / 252,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(
                                        AppSpacing.x0_5,
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.xl,
                                        ),
                                        child: ColoredBox(
                                          color: colors.fillStrong,
                                          child: camera,
                                        ),
                                      ),
                                    ),
                                    IgnorePointer(
                                      child: SvgPicture.asset(
                                        'assets/icons/entry_scan_frame.svg',
                                        excludeFromSemantics: true,
                                        colorFilter: ColorFilter.mode(
                                          colors.accentStrong,
                                          BlendMode.srcIn,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.x6),
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                invalid
                                    ? '입장권 QR 하나만 화면에 비춰 주세요.'
                                    : '관객의 티켓 QR을 네모 안에 맞춰주세요',
                                textAlign: TextAlign.center,
                                style: text.body1SemiBold.copyWith(
                                  color: colors.labelNormal,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.x2_5),
                            Text(
                              'QR을 인식하면 바로 1명이 입장해요.\n현장 결제는 첫 입장 때 신청 전체의 입금이 기록돼요.',
                              textAlign: TextAlign.center,
                              style: text.caption1Regular.copyWith(
                                color: colors.labelNeutral,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.only(
                        bottom:
                            Theme.of(context).platform == TargetPlatform.android
                            ? AppSpacing.x2
                            : 0,
                      ),
                      child: onSearch == null && !paused
                          ? const AppNotice(
                              message: '관객 명단을 조회할 권한이 없어요. QR로 입장해 주세요.',
                            )
                          : AppButton(
                              key: const ValueKey('live_entry_scanner_search'),
                              label: '이름, 전화번호로 찾기',
                              variant: AppButtonVariant.weak,
                              onPressed: onSearch,
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 입장 완료 알림을 상단바 자리에 잠시 겹쳐 띄운다 (Figma 3302:104445). 다음 관객을 맞추는 동안 인원 수와
/// 조준 틀이 움직이지 않게 본문 배치에는 넣지 않고, 글자가 커지면 인원 수 대신 위로 늘어난다.
class _NoticeOverlay extends StatelessWidget {
  const _NoticeOverlay({required this.notice, required this.child});

  final Widget? notice;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      child,
      if (notice case final banner?)
        PositionedDirectional(
          start: AppSpacing.x5,
          end: AppSpacing.x5,
          top: MediaQuery.paddingOf(context).top,
          child: ConstrainedBox(
            // 인원 수는 상단바에서 20 아래에 있다. 알림의 아래쪽을 그보다 8 위에 둡다.
            constraints: const BoxConstraints(
              minHeight: AppTopBarTokens.height + AppSpacing.x3,
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              heightFactor: 1,
              child: banner,
            ),
          ),
        ),
    ],
  );
}

class _EntryCount extends StatelessWidget {
  const _EntryCount({required this.status});
  final LiveEntryStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final label = text.caption1Medium.copyWith(color: colors.labelNormal);
    final count = text.title1Bold.copyWith(color: colors.labelNormal);
    return Semantics(
      label: '입금 확인 ${status.confirmedCount}명 중 ${status.enteredCount}명 입장',
      liveRegion: true,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.fillStrong,
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.x6,
            vertical: AppSpacing.x2_5,
          ),
          child: Text.rich(
            TextSpan(
              style: label,
              children: [
                const TextSpan(text: '입장 '),
                TextSpan(text: '${status.enteredCount}', style: count),
                TextSpan(
                  text: '  /  ',
                  style: label.copyWith(color: colors.labelNeutral),
                ),
                TextSpan(
                  text: '입금 확인 ',
                  style: label.copyWith(color: colors.labelNeutral),
                ),
                TextSpan(
                  text: '${status.confirmedCount}',
                  style: count.copyWith(color: colors.labelNeutral),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
