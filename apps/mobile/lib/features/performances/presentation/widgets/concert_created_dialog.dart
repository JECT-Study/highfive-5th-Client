import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../models/concert_detail.dart';
import '../providers/concert_creation_providers.dart';
import '../providers/concert_detail_providers.dart';
import '../providers/concert_participants_providers.dart';

/// 공연 생성 직후의 선택 (QA 3343:36857). 공고를 게시하지 않고 작성 절차만 연다.
class ConcertCreatedDialog extends ConsumerWidget {
  const ConcertCreatedDialog({super.key, required this.concert});

  final ConcertDetail concert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final route = ModalRoute.of(context)!;
    final detail = ref.watch(concertDetailProvider(concert.concertId));
    final roster = ref.watch(concertParticipantsProvider(concert.concertId));
    if (ref.watch(concertCreationSessionProvider) == null ||
        detail.isLoading ||
        detail.hasError ||
        detail.asData?.value != concert ||
        roster.isLoading ||
        roster.hasError) {
      // 권한을 다시 확인하는 동안 이전 선택을 남기거나 다른 경로를 닫지 않는다.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
      return const SizedBox.shrink();
    }

    final colors = context.colors;
    final styles = context.textStyles;
    void close(bool recruit) {
      if (context.mounted && route.isCurrent) {
        Navigator.of(context).pop(recruit);
      }
    }

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x5,
        vertical: AppSpacing.x6,
      ),
      backgroundColor: colors.raisedSurface,
      surfaceTintColor: colors.raisedSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: SizedBox(
        width: 311, // QA: 본문 폭 271과 양쪽 여백 20.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.x5,
            AppSpacing.x6 + AppSpacing.x1,
            AppSpacing.x5,
            AppSpacing.x5,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primaryTintSurface,
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.x3_5),
                    child: AppIcon(
                      AppIcons.check,
                      size: 28,
                      color: colors.accentText,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.x5),
              Text(
                '공연이 생성되었습니다!',
                textAlign: TextAlign.center,
                style: styles.title1Bold.copyWith(color: colors.labelNormal),
              ),
              const SizedBox(height: AppSpacing.x2),
              Text(
                '이제 모집 공고를 올려서\n같이 공연할 밴드를 모집해보세요!',
                textAlign: TextAlign.center,
                style: styles.body1Regular.copyWith(
                  color: colors.labelSupporting,
                ),
              ),
              const SizedBox(height: AppSpacing.x5),
              SizedBox(
                height: 46,
                child: AppButton(
                  key: const ValueKey('concertCreated_recruit'),
                  label: '모집 공고 올리기',
                  onPressed: () => close(true),
                ),
              ),
              const SizedBox(height: AppSpacing.x2),
              SizedBox(
                height: 46,
                child: AppButton(
                  key: const ValueKey('concertCreated_later'),
                  label: '나중에 하기',
                  variant: AppButtonVariant.weak,
                  onRaisedSurface: true,
                  onPressed: () => close(false),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
